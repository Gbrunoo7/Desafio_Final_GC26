import pytest
from fastapi.testclient import TestClient

from app.examples import CREATE_EXAMPLES, REPLACE_EXAMPLES
from app.main import app

client = TestClient(app)
SPEC = app.openapi()

API_SCHEMAS = [
    "Location",
    "ItineraryRequest",
    "ItineraryStop",
    "ItineraryResponse",
    "ReplaceStopRequest",
    "ReplaceStopResponse",
    "ErrorResponse",
]


def operations():
    for path, methods in SPEC["paths"].items():
        for method, operation in methods.items():
            yield f"{method.upper()} {path}", operation


def test_swagger_and_openapi_are_served():
    assert client.get("/docs").status_code == 200
    assert client.get("/openapi.json").json()["info"]["title"] == SPEC["info"]["title"]


@pytest.mark.parametrize("name,operation", list(operations()))
def test_every_route_is_documented(name, operation):
    assert operation.get("summary"), name
    assert operation.get("description"), name
    assert operation.get("tags"), name


@pytest.mark.parametrize(
    "name,operation", [item for item in operations() if item[0].startswith("POST")]
)
def test_post_routes_document_error_codes(name, operation):
    assert {"200", "404", "422", "502", "500"} <= set(operation["responses"]), name


@pytest.mark.parametrize("schema", API_SCHEMAS)
def test_every_api_field_has_description(schema):
    properties = SPEC["components"]["schemas"][schema]["properties"]
    missing = [field for field, spec in properties.items() if not spec.get("description")]
    assert not missing, f"{schema}: {missing}"


def test_post_routes_have_request_examples():
    for name, operation in operations():
        if name.startswith("POST"):
            content = operation["requestBody"]["content"]["application/json"]
            assert content.get("examples"), name


@pytest.mark.parametrize("name", list(CREATE_EXAMPLES))
def test_create_examples_work(name):
    response = client.post("/itineraries", json=CREATE_EXAMPLES[name]["value"])
    assert response.status_code == 200, response.text


@pytest.mark.parametrize("name", list(REPLACE_EXAMPLES))
def test_replace_examples_work(name):
    response = client.post("/itineraries/stops/replace", json=REPLACE_EXAMPLES[name]["value"])
    assert response.status_code == 200, response.text
