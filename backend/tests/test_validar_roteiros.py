"""O script de validação (T1-05) roda nos dados de exemplo sem violar nenhuma regra."""

from app.config import REPO_ROOT
from scripts.validar_roteiros import main


def test_all_scenarios_pass_on_example_data(capsys):
    exit_code = main(["--dados", str(REPO_ROOT / "data" / "lugares_exemplo.json")])

    output = capsys.readouterr().out
    assert exit_code == 0, output
    assert "10/10 cenários sem violação de regra." in output
    assert "Dados (para o T1):" in output


def test_real_data_from_t1_loads_whole_and_breaks_no_rule(capsys):
    """Os dados limpos pelo T1 (coleta real) passam no contrato e não violam nenhum filtro."""
    exit_code = main(["--dados", str(REPO_ROOT / "t1" / "processed" / "lugares_padronizados.json")])

    output = capsys.readouterr().out
    assert exit_code == 0, output
    assert "10/10 cenários sem violação de regra." in output
    assert "fora do contrato" not in output
