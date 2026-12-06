"""FastAPI uygulama fabrikası — middleware, router kayıtları, DB init."""
import os

from dotenv import load_dotenv

load_dotenv()

from config import AUTO_CREATE_TABLES, SENTRY_DSN, validate_settings

validate_settings()

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

import models
import models_multivideo
import models_product
from database import engine
from services.schema_patches import ensure_discover_visible_column, ensure_schema_patches
from routers.account_admin import router as account_admin_router
from routers.api_routes import router as api_router
from routers.multivideo import router as multivideo_router
from routers.auth import router as auth_v2_router
from routers.engagement import router as engagement_router
from routers.product_features import router as product_router
from upload_rate_limit_middleware import UploadRateLimitMiddleware

if SENTRY_DSN:
    try:
        import sentry_sdk
        from sentry_sdk.integrations.fastapi import FastApiIntegration

        sentry_sdk.init(dsn=SENTRY_DSN, integrations=[FastApiIntegration()], traces_sample_rate=0.1)
    except ImportError:
        print("[SENTRY] sentry-sdk yüklü değil, atlanıyor.")


def _cors_origins() -> list[str]:
    raw = os.getenv("CORS_ORIGINS", "*")
    origins = [o.strip() for o in raw.split(",") if o.strip()]
    return origins or ["*"]


def create_app() -> FastAPI:
    # Son deploy'da yeni kolonlar (Keşfet) — AUTO_CREATE_TABLES kapalı olsa da uygula.
    try:
        ensure_discover_visible_column()
    except Exception as exc:
        print(f"[schema] discover_visible patch atlandi: {exc}")

    if AUTO_CREATE_TABLES:
        models.Base.metadata.create_all(bind=engine)
        models_multivideo.Base.metadata.create_all(bind=engine)
        models_product.Base.metadata.create_all(bind=engine)
        ensure_schema_patches()

    # Sunum verisi: yerelde otomatik; canlıda yalnızca DEMO_SEED_PASSWORD verilirse (bkz. demo_seed.py).
    if AUTO_CREATE_TABLES or os.getenv("DEMO_SEED_PASSWORD", "").strip():
        try:
            from seed_data import seed
            seed()
        except Exception as exc:
            print(f"[seed] Otomatik seed hatasi: {exc}")

    app = FastAPI(
        title="Yetenek Avcısı API",
        description="Futbolcu yetenek analiz ve scout platformu için REST API",
        version="2.1.0",
        docs_url="/docs",
        redoc_url="/redoc",
        openapi_url="/openapi.json",
        contact={
            "name": "Yetenek Avcısı Team",
            "email": "info@yetenekavcisi.com",
        },
        license_info={
            "name": "MIT License",
            "url": "https://opensource.org/licenses/MIT",
        },
    )

    if not os.path.exists("static"):
        os.makedirs("static")
    app.mount("/static", StaticFiles(directory="static"), name="static")

    cors_origins = _cors_origins()
    app.add_middleware(
        CORSMiddleware,
        allow_origins=cors_origins,
        # Joker köken + kimlik bilgisi, her sitenin kullanıcı adına istek
        # atabilmesi demektir. Mobil istemci Bearer token kullandığı için
        # kimlik bilgisi yalnızca açıkça listelenen kökenlere açılır.
        allow_credentials="*" not in cors_origins,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    app.add_middleware(UploadRateLimitMiddleware)

    # v1 + geriye uyumlu kök prefix
    app.include_router(auth_v2_router, prefix="/auth")
    app.include_router(auth_v2_router, prefix="/api/v1/auth")
    # product_router önce: /players/compare ve /players/discover,
    # api_router'daki /players/{player_id} ile çakışmasın.
    # multivideo_router da api_router'dan önce: /players/multivideo/... yolları
    # /players/{player_id} tarafından yakalanmasın.
    for router in (
        product_router,
        engagement_router,
        multivideo_router,
        account_admin_router,
        api_router,
    ):
        app.include_router(router)
        app.include_router(router, prefix="/api/v1")

    return app


app = create_app()
