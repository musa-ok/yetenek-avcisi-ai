"""Sunum (demo) verisi: örnek futbolcular, scoutlar ve aralarındaki etkileşimler.

Giriş yapılabilen hesaplar (hepsinin şifresi aynı, bkz. ``demo_password``):

    arda@example.com      Futbolcu, 16 yaş — 3 analiz, puan gelişimi, video anları,
                          scout ilgisi; reşit olmadığı için iletişimde veli onayı
    emre@example.com      Futbolcu, 19 yaş — profili %100, bekleyen iletişim isteği
    yeni@example.com      Futbolcu, yeni kayıt — analiz yok, profil tamamlama önerileri
    scout@example.com     Scout (onaylı) — kayıtlı aramalar, favoriler, notlar, istekler
    bekleyen@example.com  Scout başvurusu — admin onayı bekliyor
    admin@example.com     Admin — scout başvurularını onaylar

example.com IANA'nın ayırdığı bir alan adıdır: bu adreslere e-posta gitse de kimseye ulaşmaz.

Şifre ``DEMO_SEED_PASSWORD`` ortam değişkeninden gelir. Yerel SQLite'ta değişken yoksa
``sunum2026`` kullanılır. Canlı (PostgreSQL) veritabanında değişken yoksa hiçbir şey
yapılmaz: repo herkese açık, koddaki şifreyle canlıda admin/scout hesabı açılmamalı.

    cd backend && python demo_seed.py           # demo verisi yoksa kurar
    cd backend && python demo_seed.py --reset   # demo verisini silip bugünün tarihleriyle kurar
    cd backend && python demo_seed.py --delete  # demo hesaplarını ve bağlı verileri siler
"""
from __future__ import annotations

import datetime as dt
import os
import sys
from typing import Any, Optional

from sqlalchemy import and_, or_
from sqlalchemy.orm import Session

import auth
import models
import models_multivideo as mm
import models_product as mp
from config import DATABASE_URL
from services.notifications import create_notification

DOMAIN = "example.com"
DEFAULT_PASSWORD = "sunum2026"
VIDEO_URL = "/static/deneme_video.mp4"
SCOUT_DOC_URL = "/static/demo/ornek_scout_belgesi.png"
# Uygulama yalnızca http(s) ile başlayan fotoğraf adreslerini ağdan yükler.
MEDIA_BASE = os.getenv(
    "PUBLIC_BASE_URL", "https://yetenek-avcisi-ai-wghb.onrender.com"
).rstrip("/")

PLAYER_EMAIL = f"arda@{DOMAIN}"
ADULT_PLAYER_EMAIL = f"emre@{DOMAIN}"
NEW_PLAYER_EMAIL = f"yeni@{DOMAIN}"
SCOUT_EMAIL = f"scout@{DOMAIN}"
PENDING_SCOUT_EMAIL = f"bekleyen@{DOMAIN}"
ADMIN_EMAIL = f"admin@{DOMAIN}"

ACCOUNTS = [
    ("Futbolcu (16 yaş, veli onaylı)", PLAYER_EMAIL),
    ("Futbolcu (19 yaş, profili tam)", ADULT_PLAYER_EMAIL),
    ("Yeni futbolcu (boş profil)", NEW_PLAYER_EMAIL),
    ("Scout (onaylı)", SCOUT_EMAIL),
    ("Scout başvurusu (onay bekliyor)", PENDING_SCOUT_EMAIL),
    ("Admin", ADMIN_EMAIL),
]

KEYS = ("pace", "finishing", "passing", "dribbling", "defending", "strength")
LABELS = dict(zip(KEYS, ("Hız", "Şut", "Pas", "Dripling", "Savunma", "Fizik")))

# role: forvet | kanat | orta | savunma | kaleci  → rapor metni
COPY = {
    "forvet": (
        "{first}, ceza sahası içinde doğru zamanda doğru yerde olan, bitiriciliği yüksek bir "
        "hücum oyuncusu. Topsuz koşuları savunma arkasını sürekli tehdit ediyor; ilk dokunuşu "
        "temiz ve şut kararını hızlı veriyor. Pres katkısı ve hava topu mücadelesi gelişime açık.",
        ["Bitiricilik", "Topsuz koşu", "İlk dokunuş"],
        ["Pres katkısı", "Hava topu"],
        "{first} hücumda sürekli derinlik arıyor ve ceza sahasında doğru pozisyon alıyor.",
    ),
    "kanat": (
        "{first}, hızını bire birde etkili kullanan bir kanat oyuncusu. Çizgiye inip orta "
        "açabildiği gibi içe kat edip şut da çekebiliyor. Son pas kalitesi ve topsuz alanda "
        "savunmaya yardım geliştirilmeli.",
        ["Hız", "Bire bir", "Dripling"],
        ["Son pas", "Savunma desteği"],
        "{first} çizgiye yakın oynuyor ve bire birlerde hızını kullanıyor.",
    ),
    "orta": (
        "{first}, oyunu iki yöne de okuyabilen, pas açıları yaratan bir orta saha. Baskı altında "
        "topu saklayabiliyor, dikine paslarında cesur. Ceza sahası dışından şut tehdidi ve ikili "
        "mücadele gücü artırılabilir.",
        ["Pas vizyonu", "Top saklama", "Oyun okuma"],
        ["Uzaktan şut", "İkili mücadele"],
        "{first} oyunun merkezinde topu sık alıyor ve dikine pas arıyor.",
    ),
    "savunma": (
        "{first}, pozisyon bilgisi güçlü, ikili mücadelelerde kararlı bir savunma oyuncusu. "
        "Hava toplarında etkili, geriden oyun kurulumuna temiz paslarla katkı veriyor. Geniş "
        "alanda hızlı forvetlere karşı dönüş hızı geliştirilmeli.",
        ["Hava topu", "Pozisyon alma", "Müdahale zamanlaması"],
        ["Dönüş hızı", "Uzun pas"],
        "{first} savunma hattını yönetiyor, müdahalelerini doğru zamanda yapıyor.",
    ),
    "kaleci": (
        "{first}, refleksleri güçlü ve bire birlerde soğukkanlı bir kaleci. Ceza sahası "
        "hakimiyeti iyi; ayakla oyun kurulumu modern kaleci profiline uygun. Uzun degajların "
        "isabeti artırılabilir.",
        ["Refleks", "Bire bir", "Ceza sahası hakimiyeti"],
        ["Degaj isabeti", "Ayak oyunu"],
        "{first} kale çizgisinden çıkışlarda ve reflekslerde öne çıkıyor.",
    ),
}

ARDA_REPORT = (
    "Arda, sağ kanattan içe kat eden, bitiriciliği yüksek bir forvet. İlk dokunuşu temiz, "
    "baskı altında sakin kalıyor ve sol ayağını etkili kullanıyor. Son üç analizde hız ve şut "
    "puanları düzenli yükseldi. Savunmaya geri dönüşü ve hava topu mücadelesi gelişime açık."
)
EMRE_REPORT = (
    "Emre, oyunun temposunu belirleyen bir 10 numara. Baskı altında top saklama ve hattı kıran "
    "dikine paslarda yaş grubunun belirgin şekilde üzerinde. Önde top kazanmaya istekli; "
    "uzaktan şut tercihleri ve sol ayak kullanımı geliştirilirse üst seviyeye hazır."
)

# key, ad, yaş, pozisyon, önerilen pozisyon, rapor türü, önceki OVR,
# (hız, şut, pas, dripling, savunma, fizik), şehir, kulüp, ayak, boy, kilo, avatar.
# OVR istatistiklerden hesaplanır (bkz. ovr_of).
PLAYERS: list[dict[str, Any]] = [
    dict(key="emre", name="Emre Karaca", age=19, position="Orta Saha", rec="10 Numara", kind="orta",
         prev=81, stats=(82, 80, 92, 89, 78, 83), city="İzmir", club="Ege Yıldızları U19",
         foot="Sağ", height=178, weight=71, avatar=True),
    dict(key="arda", name="Arda Yıldız", age=16, position="Forvet", rec="Santrfor", kind="forvet",
         prev=76, stats=(88, 85, 76, 86, 60, 79), city="İzmir", club="Körfez SK U17",
         foot="Sol", height=174, weight=66, avatar=False),
    dict(key="deniz", name="Deniz Kaya", age=17, position="Forvet", rec="Sol Kanat", kind="kanat",
         prev=77, stats=(93, 82, 80, 88, 60, 77), city="İstanbul", club="Boğaziçi Spor U17",
         foot="Sol", height=172, weight=63, avatar=True),
    dict(key="berat", name="Berat Özdemir", age=17, position="Orta Saha", rec="Merkez Orta Saha", kind="orta",
         prev=76, stats=(76, 72, 86, 82, 74, 78), city="Ankara", club="Başkent Gençlik U17",
         foot="Sağ", height=176, weight=68, avatar=True),
    dict(key="ege", name="Ege Aydın", age=18, position="Defans", rec="Stoper", kind="savunma",
         prev=73, stats=(74, 58, 76, 66, 90, 92), city="Bursa", club="Nilüfer Gençlik U19",
         foot="Sağ", height=186, weight=78, avatar=True),
    dict(key="omer", name="Ömer Faruk Koç", age=18, position="Forvet", rec="Santrfor", kind="forvet",
         prev=73, stats=(82, 86, 68, 76, 56, 82), city="Konya", club="Selçuklu SK U19",
         foot="Sağ", height=183, weight=76, avatar=True),
    dict(key="furkan", name="Furkan Yalçın", age=16, position="Forvet", rec="Sağ Kanat", kind="kanat",
         prev=69, stats=(88, 76, 72, 80, 52, 70), city="İzmir", club="Bornova Gençlik U17",
         foot="Sağ", height=170, weight=62, avatar=False),
    dict(key="yigit", name="Yiğit Erdem", age=19, position="Orta Saha", rec="Ön Libero", kind="orta",
         prev=None, stats=(70, 64, 80, 72, 80, 78), city="Antalya", club="Lara Spor U19",
         foot="Sağ", height=181, weight=74, avatar=False),
    dict(key="kerem", name="Kerem Aktürk", age=20, position="Defans", rec="Sağ Bek", kind="savunma",
         prev=71, stats=(84, 56, 72, 68, 80, 72), city="Ankara", club="Başkent Gençlik U21",
         foot="Sağ", height=177, weight=70, avatar=False),
    dict(key="batuhan", name="Batuhan Kılıç", age=21, position="Defans", rec="Stoper", kind="savunma",
         prev=None, stats=(66, 50, 68, 60, 86, 90), city="Kayseri", club="Erciyes SK U21",
         foot="Sol", height=189, weight=82, avatar=False),
    dict(key="efe", name="Efe Polat", age=15, position="Forvet", rec="Sol Kanat", kind="kanat",
         prev=67, stats=(87, 72, 68, 80, 50, 69), city="İzmir", club="Körfez SK U15",
         foot="Sol", height=164, weight=54, avatar=True),
    dict(key="can", name="Can Öztürk", age=17, position="Forvet", rec="Santrfor", kind="forvet",
         prev=None, stats=(82, 78, 64, 72, 48, 70), city="İstanbul", club=None,
         foot=None, height=None, weight=None, avatar=False),
    dict(key="ali", name="Ali Vural", age=15, position="Kaleci", rec="Kaleci", kind="kaleci",
         prev=64, stats=(64, 48, 70, 58, 82, 80), city="Trabzon", club="Karadeniz Gücü U15",
         foot="Sağ", height=184, weight=72, avatar=False),
    dict(key="mert", name="Mert Günay", age=16, position="Kaleci", rec="Kaleci", kind="kaleci",
         prev=None, stats=(60, 46, 68, 54, 80, 82), city="Bursa", club="Nilüfer Gençlik U17",
         foot="Sağ", height=182, weight=70, avatar=False),
    dict(key="baran", name="Baran Şahin", age=20, position="Defans", rec="Sol Bek", kind="savunma",
         prev=None, stats=(74, 46, 64, 60, 70, 70), city="Adana", club=None,
         foot="Sol", height=None, weight=None, avatar=False),
    dict(key="yusuf", name="Yusuf Demir", age=14, position="Orta Saha", rec="Merkez Orta Saha", kind="orta",
         prev=None, stats=(68, 60, 70, 66, 52, 56), city="Trabzon", club="Karadeniz Gücü U15",
         foot="Sağ", height=160, weight=50, avatar=False),
]

MOMENTS = {
    # Örnek video 18 saniye: anlar bu aralıkta.
    "arda": [
        (2, "Sağ kanattan hızlı çıkış", "pace"),
        (6, "İki oyuncuyu geçen dripling", "dribbling"),
        (11, "Ceza sahasına ara pası", "passing"),
        (15, "Sol ayakla uzak köşeye şut", "finishing"),
    ],
    "emre": [
        (3, "Baskı altında top saklama", "dribbling"),
        (8, "Hattı kıran dikine pas", "passing"),
        (13, "Önde top kazanma", "defending"),
    ],
    "deniz": [(4, "Çizgiye inip bire bir", "pace"), (12, "İçe kat edip şut", "finishing")],
    "berat": [(5, "Yön değiştiren uzun pas", "passing")],
    "ege": [(9, "Zamanında kayarak müdahale", "defending")],
}

# Arda'nın gelişim geçmişi: (kaç gün önce, OVR, statlar)
ARDA_HISTORY = [
    (40, (82, 76, 70, 78, 52, 68)),
    (18, (86, 82, 73, 83, 56, 74)),
]
EMRE_HISTORY = [(30, (80, 77, 89, 86, 75, 80))]


def ovr_of(stats) -> int:
    """Uygulamanın ana sayfasıyla aynı hesap: altı istatistiğin ortalaması (yarım yukarı)."""
    return int(sum(stats) / len(stats) + 0.5)


def demo_password() -> Optional[str]:
    password = os.getenv("DEMO_SEED_PASSWORD", "").strip()
    if password:
        return password
    if DATABASE_URL.startswith("sqlite"):
        return DEFAULT_PASSWORD
    return None


def _player_email(key: str) -> str:
    return f"{key}@{DOMAIN}"


def demo_emails() -> list[str]:
    emails = {_player_email(p["key"]) for p in PLAYERS}
    emails.update(
        {
            NEW_PLAYER_EMAIL,
            SCOUT_EMAIL,
            PENDING_SCOUT_EMAIL,
            ADMIN_EMAIL,
            f"burak.scout@{DOMAIN}",
            f"ozan.scout@{DOMAIN}",
        }
    )
    return sorted(emails)


def is_seeded(db: Session) -> bool:
    return db.query(models.User.id).filter(models.User.email == SCOUT_EMAIL).first() is not None


def reset_demo(db: Session) -> int:
    """Demo hesaplarını ve onlara bağlı tüm satırları siler. Silinen kullanıcı sayısını döner."""
    uids = [
        u.id for u in db.query(models.User.id).filter(models.User.email.in_(demo_emails()))
    ]
    if not uids:
        return 0
    sids = [
        r.id for r in db.query(mm.PlayerMultiVideo.id).filter(mm.PlayerMultiVideo.user_id.in_(uids))
    ]
    targets: dict[str, list[int]] = {
        "users": uids,
        mm.PlayerMultiVideo.__tablename__: sids,
        mp.SavedSearch.__tablename__: [
            r.id for r in db.query(mp.SavedSearch.id).filter(mp.SavedSearch.user_id.in_(uids))
        ],
        mp.Shortlist.__tablename__: [
            r.id for r in db.query(mp.Shortlist.id).filter(mp.Shortlist.owner_id.in_(uids))
        ],
    }
    # Yabancı anahtar olmadan multivideo oturumuna işaret eden player_id kolonları
    loose_player_refs = {
        mp.ScoutNote.__tablename__,
        mp.ShortlistItem.__tablename__,
        mp.ProfileView.__tablename__,
        mp.ContactRequest.__tablename__,
    }
    for table in reversed(models.Base.metadata.sorted_tables):
        conds = []
        for col in table.columns:
            for fk in col.foreign_keys:
                ids = targets.get(fk.column.table.name)
                if ids and fk.column.name == "id":
                    conds.append(col.in_(ids))
        if sids and table.name in loose_player_refs and "player_id" in table.c:
            cond = table.c.player_id.in_(sids)
            if "player_source" in table.c:
                cond = and_(cond, table.c.player_source == "multivideo")
            conds.append(cond)
        if table.name in targets and targets[table.name]:
            conds.append(table.c.id.in_(targets[table.name]))
        if conds:
            db.execute(table.delete().where(or_(*conds)))
    db.commit()
    return len(uids)


def seed_demo(
    db: Session,
    *,
    password: Optional[str] = None,
    now: Optional[dt.datetime] = None,
    reset: bool = False,
    media_base: str = MEDIA_BASE,
) -> Optional[dict[str, Any]]:
    """Demo verisini kurar. Zaten kuruluysa (ve reset istenmediyse) dokunmaz, None döner."""
    password = password or demo_password()
    if not password:
        print("[demo-seed] DEMO_SEED_PASSWORD tanımlı değil; canlı veritabanında demo verisi atlandı.")
        return None
    if reset:
        reset_demo(db)
    elif is_seeded(db):
        return None

    now = now or dt.datetime.now(dt.timezone.utc)
    hashed = auth.get_password_hash(password)
    ago = lambda **kw: now - dt.timedelta(**kw)  # noqa: E731
    phone_seq = iter(range(1, 100))

    def birth_for(age: int, offset_days: int) -> dt.datetime:
        # Son doğum günü 30–329 gün önce: yaş takvime göre tam `age` çıkar.
        return now - dt.timedelta(days=round(365.25 * age) + 30 + offset_days % 300)

    def make_user(name: str, email: str, role: str, **extra: Any) -> models.User:
        u = models.User(
            full_name=name,
            email=email,
            hashed_password=hashed,
            role=role,
            is_verified=True,
            is_active=True,
            is_profile_complete=True,
            created_at=ago(days=60),
            **extra,
        )
        db.add(u)
        db.flush()
        return u

    def phone() -> str:
        return f"+90500000{next(phone_seq):04d}"

    def skill_scores(stats, moments) -> dict[str, Any]:
        scores: dict[str, Any] = dict(zip(KEYS, stats))
        scores.update(
            analysis_version="highlight_v1",
            slot_breakdown=[
                {"slot": i + 1, "label": LABELS[k], "score": v, "attribute": k, "observed": True}
                for i, (k, v) in enumerate(zip(KEYS, stats))
            ],
            moments=[
                {"time_sec": t, "label": label, "attribute": attr} for t, label, attr in moments
            ],
        )
        return scores

    def make_session(user: models.User, p: dict[str, Any], *, stats, prev, days_ago: float,
                     visible: bool, moments=(), report: Optional[str] = None) -> mm.PlayerMultiVideo:
        ovr = ovr_of(stats)
        first = p["name"].split()[0]
        text, strengths, improvements, rationale = COPY[p["kind"]]
        when = ago(days=days_ago, hours=3)
        session = mm.PlayerMultiVideo(
            user_id=user.id,
            name=p["name"],
            age=p["age"],
            position=p["position"],
            overall_rating=ovr,
            previous_overall_rating=prev,
            profile_image_url=user.profile_image_url,
            city=p["city"],
            club_name=p["club"],
            preferred_foot=p["foot"],
            height_cm=p["height"],
            weight_kg=p["weight"],
            skill_scores=skill_scores(stats, moments),
            ai_summary_report=report or text.format(first=first),
            ai_strengths=strengths,
            ai_improvements=improvements,
            analysis_status="completed",
            discover_visible=visible,
            analysis_type="highlight_v1",
            highlight_video_url=VIDEO_URL,
            recommended_position=p["rec"],
            recommended_position_confidence=78 + (ovr % 15),
            position_rationale=rationale.format(first=first),
            position_source="ai",
            created_at=when,
            updated_at=when,
        )
        db.add(session)
        db.flush()
        return session

    # --- Futbolcular -------------------------------------------------------
    users: dict[str, models.User] = {}
    sessions: dict[str, mm.PlayerMultiVideo] = {}
    for i, p in enumerate(PLAYERS):
        avatar = f"{media_base}/static/demo/avatar_{p['key']}.png" if p["avatar"] else None
        u = make_user(
            p["name"],
            _player_email(p["key"]),
            "Futbolcu",
            phone_number=phone(),
            age=p["age"],
            birth_date=birth_for(p["age"], i * 37),
            city=p["city"],
            profile_image_url=avatar,
        )
        users[p["key"]] = u
        # Geçmiş analizler (Keşfet'te yalnızca en yenisi görünür): gelişim grafiği için
        history = {"arda": ARDA_HISTORY, "emre": EMRE_HISTORY}.get(p["key"], [])
        prev_ovr = None
        for days_ago, stats in history:
            make_session(u, p, stats=stats, prev=prev_ovr, days_ago=days_ago, visible=False)
            prev_ovr = ovr_of(stats)
        report = {"arda": ARDA_REPORT, "emre": EMRE_REPORT}.get(p["key"])
        days_ago = {"arda": 2, "emre": 4}.get(p["key"], 3 + (i % 9))
        sessions[p["key"]] = make_session(
            u, p, stats=p["stats"], prev=prev_ovr or p["prev"], days_ago=days_ago,
            visible=True, moments=MOMENTS.get(p["key"], ()), report=report,
        )

    arda, emre = users["arda"], users["emre"]
    arda_s, emre_s = sessions["arda"], sessions["emre"]
    arda_ovr, emre_ovr = arda_s.overall_rating, emre_s.overall_rating
    make_user("Kaan Yılmaz", NEW_PLAYER_EMAIL, "Futbolcu")

    # --- Scoutlar ve admin --------------------------------------------------
    scout = make_user("Selim Arslan", SCOUT_EMAIL, "Scout", phone_number=phone(), city="İzmir")
    burak = make_user("Burak Demirtaş", f"burak.scout@{DOMAIN}", "Scout", phone_number=phone(), city="Ankara")
    ozan = make_user("Ozan Çelik", f"ozan.scout@{DOMAIN}", "Scout", phone_number=phone(), city="İstanbul")
    pending = make_user(
        "Hakan Er", PENDING_SCOUT_EMAIL, "pending_scout", phone_number=phone(), city="Eskişehir",
        scout_document_url=SCOUT_DOC_URL,
    )
    admin = make_user("Yetenek Avcısı Admin", ADMIN_EMAIL, "admin")
    pending.created_at = ago(hours=5)

    # --- Profil görüntülenmeleri -------------------------------------------
    for viewer, key, days in [
        (scout, "arda", 0), (burak, "arda", 1), (ozan, "arda", 1), (scout, "arda", 3),
        (burak, "arda", 5), (ozan, "arda", 8), (scout, "emre", 0), (burak, "emre", 2),
        (ozan, "emre", 2), (scout, "deniz", 1), (scout, "furkan", 0), (ozan, "berat", 4),
    ]:
        db.add(mp.ProfileView(
            viewer_id=viewer.id, player_user_id=users[key].id, player_id=sessions[key].id,
            view_date=ago(days=days).date().isoformat(), created_at=ago(days=days, hours=2),
        ))

    # --- İletişim istekleri -------------------------------------------------
    # Selim → Arda bilerek yok: sunumda canlı gönderilip veli onayıyla kabul edilebilir.
    def contact(scout_user, key, status, message, hours, responded_hours=None, guardian=False):
        req = mp.ContactRequest(
            scout_id=scout_user.id, player_user_id=users[key].id, player_id=sessions[key].id,
            status=status, message=message, guardian_confirmed=guardian, created_at=ago(hours=hours),
            responded_at=ago(hours=responded_hours) if responded_hours is not None else None,
        )
        db.add(req)
        db.flush()
        return req

    burak_arda = contact(burak, "arda", "pending",
                         "Merhaba Arda, Başkent Gençlik U17 olarak seni deneme antrenmanına davet etmek isteriz.", 3)
    contact(ozan, "arda", "approved", "İstanbul'daki turnuvamız için seninle görüşmek isteriz.",
            24 * 6, responded_hours=24 * 5, guardian=True)
    burak_emre = contact(burak, "emre", "pending",
                         "Emre merhaba, U19 kadromuz için bir görüşme ayarlayabilir miyiz?", 20)
    scout_emre = contact(scout, "emre", "approved",
                         "Ege Yıldızları maçını izledim, kulübümüzün altyapı sorumlusuyla tanıştırmak isterim.",
                         24 * 3, responded_hours=24 * 2)
    contact(scout, "can", "pending", "Merhaba Can, son analizini çok beğendik.", 26)
    scout_deniz = contact(scout, "deniz", "declined", "Seni yakından takip ediyoruz, görüşebilir miyiz?",
                          24 * 7, responded_hours=24 * 6)

    # --- Scout araçları -----------------------------------------------------
    izmir = mp.SavedSearch(user_id=scout.id, name="İzmir U17 forvet",
                           filters_json='{"position": "Forvet", "max_age": 17, "city": "İzmir"}',
                           created_at=ago(days=10))
    keepers = mp.SavedSearch(user_id=scout.id, name="Kaleciler 65+",
                             filters_json='{"position": "Kaleci", "min_ovr": 65}', created_at=ago(days=9))
    db.add_all([izmir, keepers])
    favorites = mp.Shortlist(owner_id=scout.id, title="Favorilerim", created_at=ago(days=12))
    follow = mp.Shortlist(owner_id=scout.id, title="İzmir takibi", created_at=ago(days=8))
    db.add_all([favorites, follow])
    db.flush()
    for sl, keys in ((favorites, ("emre", "deniz", "berat")), (follow, ("furkan", "efe"))):
        for key in keys:
            db.add(mp.ShortlistItem(shortlist_id=sl.id, player_id=sessions[key].id, player_source="multivideo"))
    for key, body, visibility in [
        ("arda", "Sol ayağı sanıldığından iyi. Bir maçını yerinde izlemek isterim.", "public"),
        ("emre", "Oyun zekâsı çok iyi. Ailesiyle görüşüldü, Mart'ta tekrar değerlendirilecek.", "private"),
        ("furkan", "Hızlı ama karar verme gelişmeli. 3 ay sonra tekrar bak.", "private"),
    ]:
        db.add(mp.ScoutNote(scout_id=scout.id, player_id=sessions[key].id, player_source="multivideo",
                            body=body, visibility=visibility, created_at=ago(days=2)))
    for reviewer, key, vals in [
        # Scout puanları yapay zekâ puanına yakın: "Birleşik" puan ekranlarda tutarlı kalsın.
        (scout, "arda", (89, 84, 77, 86, 61, 78)),
        (ozan, "arda", (87, 85, 75, 85, 59, 79)),
        (scout, "emre", (83, 80, 93, 89, 77, 84)),
        (burak, "emre", (81, 79, 91, 88, 78, 82)),
    ]:
        db.add(models.MultiVideoRating(reviewer_id=reviewer.id, player_id=sessions[key].id,
                                       pac=vals[0], sho=vals[1], pas=vals[2], dri=vals[3],
                                       def_=vals[4], phy=vals[5]))
    db.commit()

    # --- Bildirimler --------------------------------------------------------
    def notify(user, kind, title, body, payload, hours):
        row = create_notification(db, user_id=user.id, kind=kind, title=title, body=body, payload=payload)
        row.created_at = ago(hours=hours)

    notify(arda, "contact_request", "Yeni iletişim isteği",
           "Burak Demirtaş seninle iletişime geçmek istiyor.", {"contact_request_id": burak_arda.id}, 3)
    notify(arda, "analysis_done", "Analizin tamamlandı", f"Yeni puanın hazır: {arda_ovr}", {"player_id": arda_s.id}, 50)
    notify(arda, "ovr_changed", "Puanın yükseldi", f"{arda_s.previous_overall_rating} → {arda_ovr}, tebrikler!",
           {"player_id": arda_s.id}, 50)
    notify(arda, "rating", "Bir scout seni puanladı", "Selim Arslan performansını değerlendirdi.",
           {"player_id": arda_s.id}, 30)
    notify(arda, "scout_note", "Profiline scout notu eklendi", "Selim Arslan: “Sol ayağı sanıldığından iyi.”",
           {"player_id": arda_s.id}, 46)
    notify(emre, "contact_request", "Yeni iletişim isteği",
           "Burak Demirtaş seninle iletişime geçmek istiyor.", {"contact_request_id": burak_emre.id}, 20)
    notify(emre, "analysis_done", "Analizin tamamlandı", f"Yeni puanın hazır: {emre_ovr}", {"player_id": emre_s.id}, 96)
    notify(scout, "contact_approved", "İletişim isteğin kabul edildi",
           "Emre Karaca iletişim bilgilerini seninle paylaştı.",
           {"contact_request_id": scout_emre.id, "player_id": emre_s.id}, 48)
    notify(scout, "saved_search_match", "“İzmir U17 forvet” aramana yeni oyuncu",
           f"Arda Yıldız · Forvet · OVR {arda_ovr}", {"player_id": arda_s.id, "saved_search_id": izmir.id}, 47)
    notify(scout, "saved_search_match", "“İzmir U17 forvet” aramana yeni oyuncu",
           f"Furkan Yalçın · Forvet · OVR {sessions['furkan'].overall_rating}", {"player_id": sessions["furkan"].id, "saved_search_id": izmir.id}, 70)
    notify(scout, "contact_declined", "İletişim isteğin reddedildi",
           "Deniz Kaya şimdilik iletişim kurmak istemiyor.", {"contact_request_id": scout_deniz.id}, 24 * 6)
    notify(admin, "admin_pending_scout", "Yeni scout başvurusu",
           "Hakan Er belge yükledi, onay bekliyor.", {"user_id": pending.id}, 5)
    for search, key in ((izmir, "arda"), (izmir, "furkan"), (izmir, "efe")):
        db.add(mp.SavedSearchHit(search_id=search.id, player_user_id=users[key].id))
    db.commit()

    return {
        "player_sessions": sorted(
            s.id for s in db.query(mm.PlayerMultiVideo.id).filter(mm.PlayerMultiVideo.user_id == arda.id)
        ),
        "adult_sessions": sorted(
            s.id for s in db.query(mm.PlayerMultiVideo.id).filter(mm.PlayerMultiVideo.user_id == emre.id)
        ),
        "visible": sorted(s.id for s in sessions.values()),
    }


def print_accounts(password: str) -> None:
    print("\nSunum hesapları (şifre hepsinde aynı: %s)" % password)
    for label, email in ACCOUNTS:
        print(f"  {label:<34} {email}")


def main(argv: list[str]) -> int:
    from database import SessionLocal

    if "--delete" in argv:
        db = SessionLocal()
        try:
            print(f"{reset_demo(db)} demo hesabı ve bağlı verileri silindi.")
        finally:
            db.close()
        return 0

    password = demo_password()
    if not password:
        print("DEMO_SEED_PASSWORD tanımlı değil. Canlı veritabanı için şifreyi ortam değişkeniyle verin.")
        return 1
    db = SessionLocal()
    try:
        result = seed_demo(db, password=password, reset="--reset" in argv)
    finally:
        db.close()
    print("Demo verisi kuruldu." if result else "Demo verisi zaten var (yeniden kurmak için --reset).")
    print_accounts(password)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
