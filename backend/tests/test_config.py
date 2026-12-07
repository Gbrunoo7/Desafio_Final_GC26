from pathlib import Path

from app.config import REPO_ROOT, Settings


def test_relative_local_data_path_is_resolved_from_repo_root():
    settings = Settings(local_data_path="t1/processed/lugares_padronizados.json", _env_file=None)
    assert settings.local_data_path == REPO_ROOT / "t1" / "processed" / "lugares_padronizados.json"
    assert settings.local_data_path.is_file()


def test_absolute_local_data_path_is_kept(tmp_path):
    target = Path(tmp_path) / "x.json"
    assert Settings(local_data_path=target, _env_file=None).local_data_path == target


def test_default_local_data_is_the_real_t1_file():
    """Sem configuração, a API usa os dados reais (o Render não precisa de LOCAL_DATA_PATH)."""
    settings = Settings(_env_file=None)
    assert settings.local_data_path == REPO_ROOT / "t1" / "processed" / "lugares_padronizados.json"
    assert settings.local_data_path.is_file()
