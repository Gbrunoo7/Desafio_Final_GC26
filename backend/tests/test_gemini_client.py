import json

import httpx
import pytest

from app.config import settings
from app.services.ai import AIUnavailableError, GeminiClient, get_llm_client

GEMINI_OK = {
    "candidates": [
        {"content": {"parts": [{"text": '{"stops": [{"id_origem": "a", "justificativa": "ok"}]}'}]}}
    ]
}


def make_client(handler) -> GeminiClient:
    transport = httpx.MockTransport(handler)
    return GeminiClient(
        api_key="chave-teste",
        model="gemini-teste",
        base_url="https://gemini.exemplo/v1beta/",
        timeout=1,
        client=httpx.AsyncClient(transport=transport),
    )


async def test_sends_prompt_and_returns_text():
    seen = {}

    def handler(request: httpx.Request) -> httpx.Response:
        seen["url"] = str(request.url)
        seen["key"] = request.headers.get("x-goog-api-key")
        seen["body"] = json.loads(request.content)
        return httpx.Response(200, json=GEMINI_OK)

    text = await make_client(handler).complete("PROMPT")

    assert json.loads(text)["stops"][0]["id_origem"] == "a"
    assert seen["url"] == "https://gemini.exemplo/v1beta/models/gemini-teste:generateContent"
    assert seen["key"] == "chave-teste"
    assert "chave-teste" not in seen["url"]
    assert seen["body"]["contents"][0]["parts"][0]["text"] == "PROMPT"
    assert seen["body"]["generationConfig"]["responseMimeType"] == "application/json"
    assert seen["body"]["generationConfig"]["thinkingConfig"] == {"thinkingBudget": 0}


async def test_ignores_thought_parts():
    answer = {"candidates": [{"content": {"parts": [{"text": "pensando...", "thought": True}, {"text": "{}"}]}}]}
    client = make_client(lambda request: httpx.Response(200, json=answer))
    assert await client.complete("PROMPT") == "{}"


async def test_http_error_is_raised():
    client = make_client(lambda request: httpx.Response(429, json={"error": "quota"}))
    with pytest.raises(httpx.HTTPStatusError):
        await client.complete("PROMPT")


async def test_blocked_response_without_candidates_is_unavailable():
    client = make_client(lambda request: httpx.Response(200, json={"promptFeedback": {}}))
    with pytest.raises(AIUnavailableError):
        await client.complete("PROMPT")


def test_no_client_without_key(monkeypatch):
    monkeypatch.setattr(settings, "ai_api_key", "")
    assert get_llm_client() is None


def test_gemini_client_with_key(monkeypatch):
    monkeypatch.setattr(settings, "ai_api_key", "abc")
    assert isinstance(get_llm_client(), GeminiClient)


async def test_overloaded_503_is_retried_once(monkeypatch):
    monkeypatch.setattr("app.services.ai.RETRY_DELAY_SECONDS", 0)
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request)
        if len(calls) == 1:
            return httpx.Response(503, json={"error": "overloaded"})
        return httpx.Response(200, json=GEMINI_OK)

    text = await make_client(handler).complete("PROMPT")

    assert len(calls) == 2
    assert json.loads(text)["stops"][0]["id_origem"] == "a"


async def test_persistent_503_raises_after_single_retry(monkeypatch):
    monkeypatch.setattr("app.services.ai.RETRY_DELAY_SECONDS", 0)
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request)
        return httpx.Response(503, json={"error": "overloaded"})

    with pytest.raises(httpx.HTTPStatusError):
        await make_client(handler).complete("PROMPT")
    assert len(calls) == 2


async def test_quota_429_is_not_retried():
    calls = []

    def handler(request: httpx.Request) -> httpx.Response:
        calls.append(request)
        return httpx.Response(429, json={"error": "quota"})

    with pytest.raises(httpx.HTTPStatusError):
        await make_client(handler).complete("PROMPT")
    assert len(calls) == 1
