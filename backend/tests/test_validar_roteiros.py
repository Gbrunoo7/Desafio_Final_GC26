"""O script de validação (T1-05) roda nos dados de exemplo sem violar nenhuma regra."""

from app.config import REPO_ROOT
from scripts.validar_roteiros import main


def test_all_scenarios_pass_on_example_data(capsys):
    exit_code = main(["--dados", str(REPO_ROOT / "data" / "lugares_exemplo.json")])

    output = capsys.readouterr().out
    assert exit_code == 0, output
    assert "10/10 cenários sem violação de regra." in output
    assert "Dados (para o T1):" in output
