from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_preflight_allows_web_client():
    response = client.options(
        "/itineraries",
        headers={
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "Content-Type",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] in ("*", "http://localhost:5173")


def test_simple_request_has_cors_header():
    response = client.get("/health", headers={"Origin": "http://localhost:5173"})

    assert response.status_code == 200
    assert "access-control-allow-origin" in response.headers
