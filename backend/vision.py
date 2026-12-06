import os
import time
import json
from dotenv import load_dotenv

try:
    from google import genai
    from google.genai import types as genai_types
except Exception:  # paket yoksa analiz devre dışı kalır
    genai = None
    genai_types = None

# ── API Key ───────────────────────────────────────────────────────────────────
_env_path = os.path.join(os.path.dirname(os.path.dirname(__file__)), '.env')
GEMINI_API_KEY = None  # type: str | None

try:
    with open(_env_path, 'r') as _f:
        for _line in _f:
            if _line.strip().startswith('GEMINI_API_KEY='):
                GEMINI_API_KEY = _line.strip().split('=', 1)[1].strip()
                break
except Exception:
    pass

if not GEMINI_API_KEY:
    load_dotenv(_env_path)
    GEMINI_API_KEY = os.getenv('GEMINI_API_KEY')

# gemini-2.5-flash kullanımdan kalktı (1 Aralık 2026'dan beri Google onu
# gemini-3.5-flash-lite'a yönlendiriyor). Ücretsiz planda olan, video kabul eden
# en yeni kararlı Flash: gemini-3.8-flash. Model bulunamazsa (404) yedeğe geçilir.
GEMINI_MODEL = os.getenv('GEMINI_MODEL', 'gemini-3.8-flash')
GEMINI_FALLBACK_MODEL = os.getenv('GEMINI_FALLBACK_MODEL', 'gemini-3.5-flash-lite')

# Gemini 3 ve sonrası temperature/top_p/top_k'yı yok sayıyor; sonraki nesillerde
# bu alanlar HTTP 400 döndürecek. O yüzden gönderilmiyor. Düşünme (thinking)
# token'ları çıktı sınırına dahil: JSON yarıda kesilmesin diye sınır geniş.
_GENERATION_CONFIG = {
    'max_output_tokens': 32768,
    'response_mime_type': 'application/json',
}


class _GeminiModel:
    """google-genai istemcisi için ince sarmalayıcı.

    Eski `GenerativeModel.generate_content(contents, request_options=...)`
    çağrı biçimini korur; zaman aşımı saniye cinsinden verilir.
    """

    def __init__(self, client, model_name: str, config: dict, fallback: str | None = None):
        self._client = client
        self._model_name = model_name
        self._fallback = fallback
        self._config = dict(config)

    @property
    def model_name(self) -> str:
        return self._model_name

    def generate_content(self, contents, request_options: dict | None = None):
        config = dict(self._config)
        timeout_sec = (request_options or {}).get('timeout')
        if timeout_sec:
            # google-genai zaman aşımını milisaniye bekler.
            config['http_options'] = genai_types.HttpOptions(timeout=int(timeout_sec * 1000))

        def call():
            return self._client.models.generate_content(
                model=self._model_name,
                contents=contents,
                config=genai_types.GenerateContentConfig(**config),
            )

        try:
            return call()
        except Exception as exc:
            # Model kaldırılmış/adı yanlışsa analiz tamamen durmasın: yedek modele geç.
            if getattr(exc, 'code', None) != 404 or not self._fallback or self._fallback == self._model_name:
                raise
            print(f'[VISION] ⚠️  {self._model_name} bulunamadı, {self._fallback} kullanılıyor.')
            self._model_name = self._fallback
            return call()


_client = None
_model = None
if genai and GEMINI_API_KEY:
    try:
        _client = genai.Client(api_key=GEMINI_API_KEY)
        _model = _GeminiModel(_client, GEMINI_MODEL, _GENERATION_CONFIG, GEMINI_FALLBACK_MODEL)
        print(f'[VISION] Gemini hazır ({GEMINI_MODEL}).')
    except Exception as _exc:  # yanlış anahtar biçimi vb.
        print(f'[VISION] ⚠️  Gemini istemcisi kurulamadı: {_exc}')
else:
    print('[VISION] ⚠️  Gemini API Key bulunamadı!')

# ── Constants ─────────────────────────────────────────────────────────────────
_INT_FIELDS = [
    'overall_rating', 'pace', 'finishing', 'passing', 'dribbling',
    'defending', 'strength', 'technical_ability', 'physical_attributes',
    'tactical_awareness', 'mental_attributes',
]

# Yapay zekâ servisine ulaşılamadı (kota, anahtar, zaman aşımı). Videonun
# kendisiyle ilgisi yok: "uyumsuz video" diye gösterilmemeli.
TECHNICAL_ERROR_KEY = 'technical_error'

_ERROR_RESULT = {
    TECHNICAL_ERROR_KEY: 'unavailable',
    'overall_rating': 10, 'pace': 10, 'finishing': 10, 'passing': 10,
    'dribbling': 10, 'defending': 10, 'strength': 10, 'technical_ability': 10,
    'physical_attributes': 10, 'tactical_awareness': 10, 'mental_attributes': 10,
    'ai_strengths': ['Analiz tamamlanamadı.'],
    'ai_improvements': ['Teknik sorun nedeniyle analiz yapılamadı.'],
    'ai_scout_report': '⚠️ HATA: Analiz sırasında teknik bir sorun oluştu.',
}

MISMATCH_REPORT_PREFIX = 'Uyumsuz video'
MISMATCH_USER_MESSAGE = (
    'Uyumsuz video: Yüklediğiniz görüntü seçilen mevki veya yetenek testi ile '
    'uyuşmuyor. Lütfen doğru videoyu yükleyin.'
)


def classify_ai_error(exc: BaseException) -> str:
    """'quota' (429 / RESOURCE_EXHAUSTED), 'config' (anahtar/model hatası) veya 'unavailable'."""
    code = getattr(exc, 'code', None)
    text = str(exc).upper()
    if code == 429 or 'RESOURCE_EXHAUSTED' in text or 'QUOTA' in text:
        return 'quota'
    if code in (400, 401, 403, 404) and (
        'API_KEY' in text or 'PERMISSION' in text or 'NOT_FOUND' in text or 'API KEY' in text
    ):
        return 'config'
    return 'unavailable'


def _normalize_mismatch_message(raw: str) -> str:
    text = (raw or '').strip()
    if not text:
        return MISMATCH_USER_MESSAGE
    if text.lower().startswith('uyumsuz video'):
        return text
    return f'{MISMATCH_REPORT_PREFIX}: {text}'

# ── Helpers ───────────────────────────────────────────────────────────────────
# Gemini Files API'nin videoyu işlemesi için beklenecek azami süre.
_FILE_READY_TIMEOUT_SEC = float(os.getenv('GEMINI_FILE_TIMEOUT_SEC', '300'))
_FILE_POLL_INTERVAL_SEC = 2.0


def _upload_and_wait(path: str, timeout_sec: float | None = None):
    """Upload video to Gemini Files API and block until ACTIVE (with a deadline)."""
    import shutil, uuid
    clean_path = f'/tmp/upload_{uuid.uuid4().hex}.mp4'
    shutil.copy2(path, clean_path)
    try:
        file = _client.files.upload(file=clean_path, config={'mime_type': 'video/mp4'})
    finally:
        try:
            os.remove(clean_path)
        except Exception:
            pass

    limit = _FILE_READY_TIMEOUT_SEC if timeout_sec is None else timeout_sec
    deadline = time.monotonic() + limit
    while True:
        state = _state_name(_client.files.get(name=file.name).state)
        if state == 'ACTIVE':
            return file
        if state not in ('PROCESSING', 'STATE_UNSPECIFIED'):
            _delete_remote_file(file)
            raise RuntimeError(f'Dosya işlenemedi: {file.name} (state={state})')
        if time.monotonic() >= deadline:
            _delete_remote_file(file)
            raise TimeoutError(
                f'Gemini dosyayı {int(limit)} sn içinde hazırlayamadı: {file.name}'
            )
        time.sleep(_FILE_POLL_INTERVAL_SEC)


def _state_name(state) -> str:
    if state is None:
        return 'STATE_UNSPECIFIED'
    return str(getattr(state, 'name', state)).split('.')[-1].upper()


def _delete_remote_file(file) -> None:
    if file is None or _client is None:
        return
    try:
        _client.files.delete(name=file.name)
    except Exception:
        pass


def validate_slot_video(video_path: str, position: str, skill_name: str) -> dict:
    """
    Tek slot yüklemeden önce: video bu test ile uyumlu mu?
    Returns: {"compatible": bool, "message": str}
    """
    if not _model or not video_path or not os.path.exists(video_path):
        return {'compatible': True, 'message': 'OK'}

    uploaded = None
    try:
        uploaded = _upload_and_wait(video_path)
        prompt = f"""
You are validating ONE upload for a football scouting app.
Position: **{position}**
Required test for this slot: **{skill_name}**

Rules:
- "20 Metre Düz Koşu": video MUST show a straight-line sprint (~20m), NOT shooting, dribbling, or goalkeeper drills.
- "10 Metre Yokuş Yukarı Koşu": video MUST show uphill sprint, NOT flat skill drills unrelated to running uphill.
- Goalkeeper skills: must show goalkeeper actions.
- Striker/winger skills: must show attacking actions, NOT pure GK.
- If the clip is another sport, unrelated activity, or clearly the WRONG test for "{skill_name}" → compatible=false.

Return ONLY JSON:
{{
  "compatible": true or false,
  "message": "OK" or "Uyumsuz video: <short Turkish reason>"
}}
"""
        response = _model.generate_content(
            [uploaded, prompt],
            request_options={'timeout': 120},
        )
        raw = (
            response.text.replace('```json', '').replace('```', '').strip()
        )
        data = json.loads(raw)
        compatible = data.get('compatible', True) is True
        message = str(data.get('message') or 'OK')
        if not compatible:
            message = _normalize_mismatch_message(message)
        return {'compatible': compatible, 'message': message}
    except Exception as exc:
        print(f'[VISION] Slot validate failed (strict): {exc}')
        return {
            'compatible': False,
            'message': 'Video doğrulanamadı. Lütfen net çekimle tekrar yükleyin.',
        }
    finally:
        if uploaded:
            try:
                _delete_remote_file(uploaded)
            except Exception:
                pass


# ── Public API ────────────────────────────────────────────────────────────────
def analyze_multiple_videos(
    video_paths: list,
    position: str,
    skill_names: list = None,
) -> dict:
    """
    Upload up to 3 football videos and return a structured JSON analysis.
    Mismatch (clearly wrong position) → all scores = 10, report starts with ⚠️ HATA.
    """
    if not _model:
        return dict(_ERROR_RESULT)

    uploaded: list = []
    try:
        for path in video_paths:
            if path and os.path.exists(path):
                print(f'[VISION] Yükleniyor → {path}')
                uploaded.append(_upload_and_wait(path))

        if not uploaded:
            print('[VISION] ⚠️  Geçerli video bulunamadı.')
            return dict(_ERROR_RESULT)

        from position_skills_config import (
            get_attributes_for_position,
            get_position_code,
            get_skills_for_position,
            get_kosu_slot_numbers,
        )

        pos_code = get_position_code(position)
        skills_cfg = get_skills_for_position(position) or []
        attrs = get_attributes_for_position(position) or []
        kosu_slots = get_kosu_slot_numbers(position)
        skill_lines = "\n".join(
            f"- Slot {s['slot']}: {s['name']} — {s['description']}"
            + (
                " (2 video: 20m düz koşu + 10m yokuş yukarı)"
                if s.get("is_kosu_slot")
                else ""
            )
            for s in skills_cfg
        )
        attrs_line = ", ".join(attrs) if attrs else "general football skills"
        sprint_block = ""
        if kosu_slots:
            sprint_block = f"""
=== HIZ SLOTS ({kosu_slots}) ===
Each marked slot needs TWO clips: 20m flat sprint then 10m uphill sprint.
Other slots: one normal skill video. Wrong clip → "Uyumsuz video".
"""

        prompt = f"""
You are a strict, elite professional football scout AI (prompt version: position_{pos_code}_v2).
You are analyzing {len(uploaded)} video clip(s) of a player claiming to play in the following position: **{position}** (code: {pos_code})

=== POSITION SKILL VIDEOS (from app config) ===
The player should demonstrate these skills in the uploaded clips:
{skill_lines or '- General position-appropriate actions'}
{sprint_block}
Primary attributes to evaluate: {attrs_line}.

=== STEP 1: STRICT POSITION VERIFICATION ===
Before analyzing any skills, you MUST verify if the player's actions in the videos match the requested '{position}' role.
- 'Kaleci' (Goalkeeper): You MUST see goalkeeping actions (diving, saving, using hands, wearing gloves, being in goal). If the player is exclusively shooting goals, dribbling, or doing striker drills -> THIS IS A MISMATCH.
- 'Forvet' (Striker) / 'Kanat' (Winger): You MUST see attacking and finishing actions. If the player is catching balls with their hands -> THIS IS A MISMATCH.
- 'Stoper' (Defender) / 'Bek' (Fullback): You MUST see defending, tackling, or clearing.
- 'Orta Saha' / 'CM' / 'On Numara' (Midfielder): You MUST see passing, playmaking, or ball control.
Note: Basic running/fitness drills are acceptable for any position, but performing completely different specialized football skills is NOT acceptable.

=== STEP 2: IF MISMATCH DETECTED ===
If the videos show a COMPLETELY DIFFERENT football position than '{position}' or show non-football activities, you MUST fail the analysis.
You must return EXACTLY this JSON output (scores set to 10, and specific Turkish error messages):
{{
    "overall_rating": 10,
    "pace": 10, "finishing": 10, "passing": 10, "dribbling": 10,
    "defending": 10, "strength": 10, "technical_ability": 10,
    "physical_attributes": 10, "tactical_awareness": 10, "mental_attributes": 10,
    "ai_strengths": ["Hata: Uyumsuz mevki tespit edildi."],
    "ai_improvements": ["Lütfen seçilen mevkiye uygun video yükleyin."],
    "ai_scout_report": "Uyumsuz video: Yüklenen videolar seçilen '{position}' mevkisi veya yüklenen test türü ile uyuşmuyor."
}}

=== STEP 3: IF VALID MATCH (NORMAL CASE) ===
If the videos generally match the '{position}' role, score the football skills objectively on a scale of 1 to 100.
Return this JSON structure:
{{
    "overall_rating": <int>,
    "pace": <int>,
    "finishing": <int>,
    "passing": <int>,
    "dribbling": <int>,
    "defending": <int>,
    "strength": <int>,
    "technical_ability": <int>,
    "physical_attributes": <int>,
    "tactical_awareness": <int>,
    "mental_attributes": <int>,
    "ai_strengths": [
        "Hız: XX/100 - [Detailed observation written in Turkish]",
        "Teknik: XX/100 - [Detailed observation written in Turkish]"
    ],
    "ai_improvements": [
        "Pas: XX/100 - [Area for improvement written in Turkish]",
        "Defans: XX/100 - [Area for improvement written in Turkish]"
    ],
    "ai_scout_report": "[A detailed, professional scout report written entirely in TURKISH evaluating the player's performance in the {position} role.]"
}}

CRITICAL RULE: ALL TEXT VALUES IN THE JSON OUTPUT (reports, strengths, improvements) MUST BE WRITTEN IN TURKISH. RETURN ONLY VALID JSON FORMAT.
"""
        response = _model.generate_content(
            uploaded + [prompt],
            request_options={'timeout': 600},
        )

        raw = (
            response.text
            .replace('```json', '').replace('```JSON', '').replace('```', '')
            .strip()
        )
        result: dict = json.loads(raw)

        # Normalize integer fields
        for field in _INT_FIELDS:
            try:
                result[field] = max(1, min(100, int(result.get(field, 40))))
            except (TypeError, ValueError):
                result[field] = 40

        # Ensure list fields
        if not isinstance(result.get('ai_strengths'), list) or not result['ai_strengths']:
            result['ai_strengths'] = ['Genel performans değerlendirildi.']
        if not isinstance(result.get('ai_improvements'), list) or not result['ai_improvements']:
            result['ai_improvements'] = ['Gelişime açık alanlar tespit edildi.']
        if not result.get('ai_scout_report'):
            result['ai_scout_report'] = 'Analiz tamamlandı.'

        report_lower = (result.get('ai_scout_report') or '').lower()
        mismatch_hit = any(
            w in report_lower
            for w in ('uyumsuz', 'mismatch', 'eşleşmiyor', '⚠️ hata')
        )
        if mismatch_hit or (
            result.get('overall_rating', 100) <= 10 and 'hata' in report_lower
        ):
            result['ai_scout_report'] = _normalize_mismatch_message(
                result.get('ai_scout_report', '')
            )
            result['overall_rating'] = 10

        print(f'[VISION] ✅ Analiz bitti. Overall: {result["overall_rating"]}')
        return result

    except Exception as exc:
        print(f'[VISION ERROR] {type(exc).__name__}: {exc}')
        return dict(_ERROR_RESULT)

    finally:
        for vf in uploaded:
            try:
                _delete_remote_file(vf)
            except Exception:
                pass


def analyze_slot_video(
    video_path: str,
    position: str,
    skill_label: str,
    *,
    slot: int | None = None,
    phase: str | None = None,
) -> dict:
    """
    Tek slot / tek klip analizi. Rubrik odaklı puan.
    Returns: score, confidence, compatible, message, observation, timing_sec, timing_estimated
    """
    from services.slot_rubrics import get_rubric_for_label
    from services.slot_scoring import attribute_for_label

    fallback = {
        'score': 40,
        'confidence': 0.3,
        'compatible': False,
        'message': MISMATCH_USER_MESSAGE,
        'observation': 'Analiz tamamlanamadı.',
        'timing_sec': None,
        'timing_estimated': False,
        'attribute': attribute_for_label(skill_label),
        'slot': slot,
        'phase': phase,
        'label': skill_label,
        'skill': skill_label.split('—')[0].strip() if '—' in skill_label else skill_label,
    }
    if not _model or not video_path or not os.path.exists(video_path):
        return fallback

    uploaded = None
    try:
        uploaded = _upload_and_wait(video_path)
        rubric = get_rubric_for_label(skill_label, position)
        prompt = f"""
You are scoring ONE football scouting test clip.
Position: **{position}**
Test label: **{skill_label}**
Slot: {slot or 'N/A'} | Phase: {phase or 'skill'}

{rubric}

Return ONLY JSON:
{{
  "compatible": true or false,
  "message": "OK" or "Uyumsuz video: <short Turkish reason>",
  "score": <int 1-100>,
  "confidence": <float 0.0-1.0>,
  "observation": "<2-3 sentences Turkish, this test only>",
  "timing_sec": <float or null>,
  "timing_estimated": true or false
}}
"""
        response = _model.generate_content(
            [uploaded, prompt],
            request_options={'timeout': 180},
        )
        raw = response.text.replace('```json', '').replace('```', '').strip()
        data = json.loads(raw)
        compatible = data.get('compatible', True) is True
        message = str(data.get('message') or 'OK')
        if not compatible:
            message = _normalize_mismatch_message(message)
            return {
                **fallback,
                'compatible': False,
                'message': message,
                'observation': message,
            }
        try:
            score = max(1, min(100, int(data.get('score', 40))))
        except (TypeError, ValueError):
            score = 40
        try:
            confidence = float(data.get('confidence', 0.7))
            confidence = max(0.0, min(1.0, confidence))
        except (TypeError, ValueError):
            confidence = 0.7
        timing = data.get('timing_sec')
        if timing is not None:
            try:
                timing = round(float(timing), 2)
            except (TypeError, ValueError):
                timing = None
        skill_short = skill_label.split('—')[0].strip() if '—' in skill_label else skill_label
        return {
            'score': score,
            'confidence': confidence,
            'compatible': True,
            'message': 'OK',
            'observation': str(data.get('observation') or '').strip() or 'Değerlendirme tamamlandı.',
            'timing_sec': timing,
            'timing_estimated': bool(data.get('timing_estimated', timing is not None)),
            'attribute': attribute_for_label(skill_label),
            'slot': slot,
            'phase': phase,
            'label': skill_label,
            'skill': skill_short,
        }
    except Exception as exc:
        print(f'[VISION] analyze_slot_video error: {exc}')
        return {**fallback, 'message': f'Analiz hatası: {exc}'}
    finally:
        if uploaded:
            try:
                _delete_remote_file(uploaded)
            except Exception:
                pass


def analyze_player_video_advanced(video_path: str, position: str) -> dict:
    """Single-video wrapper — delegates to analyze_multiple_videos."""
    return analyze_multiple_videos([video_path], position)


def analyze_highlight_video(video_path: str) -> dict:
    """
    Maç özeti / antrenman / skill drill videosundan ölçülebilir FIFA statları.
    Yalnızca videoda doğrudan gözlemlenen alanlar puanlanır; tahmin yapılmaz.
    """
    if not _model or not video_path or not os.path.exists(video_path):
        return {**_ERROR_RESULT, TECHNICAL_ERROR_KEY: 'unavailable' if _model else 'config'}

    from position_skills_config import POSITIONS

    positions_line = ", ".join(POSITIONS)
    uploaded = None
    try:
        uploaded = _upload_and_wait(video_path)
        prompt = f"""
You are an elite football scout AI. Analyze this single uploaded clip (training drill, skill test, or match highlights).

CRITICAL RULES — evidence-based scoring only:
1. Classify footage_type: "skill_drill" | "match_highlights" | "training_mixed"
2. Identify primary_focus in Turkish (e.g. "şut antrenmanı", "pas çalışması", "maç özeti").
3. Score ONLY stats you directly observe in the video. Put them in measured_stats.
4. Do NOT score pace, passing, dribbling, defending, or strength if the clip shows only shooting/finishing.
   Example: shooting-only drill → measured_stats may contain ONLY "finishing" (optionally "strength" if shot power is clearly visible).
5. Never copy the same observation text to every stat. Do not invent match actions not shown.
6. overall_rating = average of measured_stats only (not guessed stats).
7. If footage is not football, set overall_rating to 10 and measured_stats empty.

Allowed position labels (EXACTLY one for recommended_position):
{positions_line}

Return JSON only:
{{
  "footage_type": "skill_drill" | "match_highlights" | "training_mixed",
  "primary_focus": "<short Turkish label>",
  "recommended_position": "<one label from list>",
  "position_confidence": <int 0-100, lower if drill-only>,
  "position_rationale": "<2-3 Turkish sentences; mention limited footage if drill>",
  "overall_rating": <int 1-100, from measured_stats average only>,
  "measured_stats": {{
    "finishing": <int> 
  }},
  "ai_strengths": ["<Turkish, only from observed actions>", "..."],
  "ai_improvements": ["<Turkish, only from observed actions>", "..."],
  "ai_scout_report": "<Single consolidated scout report in Turkish. One paragraph. Explain what was observed and which stats could NOT be measured.>",
  "key_moments": [
    {{"time_sec": <int, seconds from the start of the clip>, "attribute": "<one of the measured_stats keys>", "label": "<max 6 Turkish words, e.g. 'Sol ayakla uzak köşeye şut'>"}}
  ]
}}

key_moments: 2-6 of the most telling actions, in chronological order, with accurate timestamps.
Only include moments you can actually see. Empty list if none.

measured_stats keys allowed: pace, finishing, passing, dribbling, defending, strength.
Include ONLY keys with direct video evidence. Omit unobserved keys entirely.
ALL text MUST be Turkish. JSON only.
"""
        response = _model.generate_content(
            [uploaded, prompt],
            request_options={"timeout": 600},
        )
        raw = (
            response.text.replace("```json", "").replace("```JSON", "").replace("```", "").strip()
        )
        result: dict = json.loads(raw)
        result = _normalize_highlight_result(result)

        if not isinstance(result.get("ai_strengths"), list):
            result["ai_strengths"] = ["Gözlemlenen performans değerlendirildi."]
        if not isinstance(result.get("ai_improvements"), list):
            result["ai_improvements"] = ["Gelişim alanları raporda belirtildi."]
        if not result.get("ai_scout_report"):
            result["ai_scout_report"] = "Video analizi tamamlandı."

        result["compatible"] = result.get("overall_rating", 50) > 15
        return result
    except Exception as exc:
        print(f"[VISION] analyze_highlight_video error: {type(exc).__name__}: {exc}")
        return {**_ERROR_RESULT, TECHNICAL_ERROR_KEY: classify_ai_error(exc)}
    finally:
        if uploaded:
            try:
                _delete_remote_file(uploaded)
            except Exception:
                pass


_HIGHLIGHT_ATTR_LABELS = {
    "pace": "Hız",
    "finishing": "Bitiricilik",
    "passing": "Pas",
    "dribbling": "Dripling",
    "defending": "Defans",
    "strength": "Fizik",
}
_HIGHLIGHT_FIFA_KEYS = tuple(_HIGHLIGHT_ATTR_LABELS.keys())


def _normalize_highlight_result(result: dict) -> dict:
    """Yalnızca measured_stats'tan puan üret; tekrarlayan yorum/ tahmin kaldır."""
    rec = str(result.get("recommended_position") or "").strip()
    from position_skills_config import POSITIONS

    if rec not in POSITIONS:
        for p in POSITIONS:
            if p.lower() in rec.lower() or rec.lower() in p.lower():
                rec = p
                break
        else:
            rec = rec or "Orta Saha"
    result["recommended_position"] = rec

    try:
        result["position_confidence"] = max(
            0, min(100, int(result.get("position_confidence", 50)))
        )
    except (TypeError, ValueError):
        result["position_confidence"] = 50

    measured_raw = result.get("measured_stats")
    if not isinstance(measured_raw, dict):
        measured_raw = {}
        for key in _HIGHLIGHT_FIFA_KEYS:
            val = result.get(key)
            if val is not None:
                measured_raw[key] = val

    for key in _HIGHLIGHT_FIFA_KEYS:
        result[key] = None

    breakdown: list[dict] = []
    observed_scores: list[int] = []
    for key in _HIGHLIGHT_FIFA_KEYS:
        if key not in measured_raw:
            continue
        try:
            score = max(1, min(100, int(measured_raw[key])))
        except (TypeError, ValueError):
            continue
        result[key] = score
        observed_scores.append(score)
        breakdown.append(
            {
                "slot": 1,
                "skill": result.get("primary_focus") or "Video analizi",
                "label": _HIGHLIGHT_ATTR_LABELS[key],
                "score": score,
                "attribute": key,
                "observation": "",
                "observed": True,
            }
        )

    if observed_scores:
        result["overall_rating"] = max(
            1, min(100, round(sum(observed_scores) / len(observed_scores)))
        )
    else:
        try:
            result["overall_rating"] = max(
                1, min(100, int(result.get("overall_rating", 10)))
            )
        except (TypeError, ValueError):
            result["overall_rating"] = 10

    result["slot_breakdown"] = breakdown
    result["analysis_version"] = "highlight_v1"
    result["key_moments"] = _normalize_key_moments(result.get("key_moments"))
    return result


_MAX_KEY_MOMENTS = 8


def _normalize_key_moments(raw) -> list[dict]:
    """Zaman damgalı anları temizle: geçerli saniye, kısa etiket, sıralı, tekrarsız."""
    if not isinstance(raw, list):
        return []
    seen: set[int] = set()
    moments: list[dict] = []
    for item in raw:
        if not isinstance(item, dict):
            continue
        try:
            sec = int(round(float(item.get("time_sec"))))
        except (TypeError, ValueError):
            continue
        label = " ".join(str(item.get("label") or "").split())[:60]
        if sec < 0 or sec > 60 * 60 or not label or sec in seen:
            continue
        attribute = item.get("attribute")
        moments.append(
            {
                "time_sec": sec,
                "label": label,
                "attribute": attribute if attribute in _HIGHLIGHT_FIFA_KEYS else None,
            }
        )
        seen.add(sec)
    moments.sort(key=lambda m: m["time_sec"])
    return moments[:_MAX_KEY_MOMENTS]
