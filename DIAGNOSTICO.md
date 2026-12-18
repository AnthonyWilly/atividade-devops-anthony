# Diagnóstico

<!-- Preencha cada seção abaixo. Não renomeie nem remova os títulos: a correção é automática
     e procura exatamente estes títulos. Comentários como este são ignorados. -->

## Agente e modelo
<!-- Qual agente de código e qual modelo você usou. -->
Claude Code (app desktop), com o modelo Claude Opus 5.5 (`claude-opus-5-5`).

## Trecho do log entregue ao agente
<!-- Cole o trecho do log do GitHub Actions que você passou para o agente. -->
Log do job `test` no primeiro run da `main` (commit `3b23988`):

```
platform linux -- Python 3.12.16, pytest-9.2.0, pluggy-1.7.0
collected 7 items

tests/test_descontos.py ....                                             [ 57%]
tests/test_relatorio.py .F.                                              [100%]

=================================== FAILURES ===================================
________________ test_pedido_feito_a_noite_conta_no_dia_da_loja ________________

    def test_pedido_feito_a_noite_conta_no_dia_da_loja():
        # Pedido feito às 22h30 do dia 1º de março no horário da loja.
        pedidos = [{"criado_em": instante(2026, 3, 2, 1, 30), "valor_centavos": 4990}]
>       assert vendas_por_dia(pedidos) == {"2026-03-01": 4990}
E       AssertionError: assert {'2026-03-02': 4990} == {'2026-03-01': 4990}

tests/test_relatorio.py:22: AssertionError
=========================== short test summary info ============================
FAILED tests/test_relatorio.py::test_pedido_feito_a_noite_conta_no_dia_da_loja - AssertionError: assert {'2026-03-02': 4990} == {'2026-03-01': 4990}
========================= 1 failed, 6 passed in 0.03s ==========================
Error: Process completed with exit code 1.
```

## Causa apontada pelo agente
<!-- Com suas palavras: qual foi a causa que o agente apontou para a falha. -->
A função `data_do_pedido` em `loja/relatorio.py` convertia o timestamp com
`datetime.fromtimestamp(criado_em)`, sem informar fuso horário. Assim, o Python usa o fuso da
máquina que roda o código. O pedido do teste foi feito às 01:30 UTC do dia 2/3, que são 22:30
do dia 1/3 em Campina Grande (UTC−3). Na minha máquina (fuso `America/Sao_Paulo`, também −03)
o resultado dava 1/3 por coincidência. No runner do GitHub, que roda em UTC, o pedido caía no
dia 2/3 e o teste falhava. Ou seja, o bug estava no código, não no CI: o relatório dependia do
fuso de quem o gera, e não do calendário da loja.

## A causa estava certa?
<!-- Sim ou não, e como você verificou. -->
Sim. Verifiquei reproduzindo a falha localmente, trocando só a variável `TZ`, sem alterar
código:

- `TZ=UTC pytest`: 1 falha (a mesma do CI);
- `TZ=Asia/Tokyo pytest`: 3 falhas;
- `TZ=America/Sao_Paulo pytest`: 7 passam (por isso passava na minha máquina).

Depois da correção, `ruff check .` passou e `pytest` passou nos 7 testes em todos estes fusos:
`UTC`, `America/Sao_Paulo`, `America/Fortaleza`, `Asia/Tokyo`, `America/Los_Angeles`,
`Pacific/Kiritimati` (UTC+14) e `Pacific/Pago_Pago` (UTC−11). A imagem Docker, rodando com
`TZ=Asia/Tokyo`, imprimiu as mesmas datas. O run seguinte da `main` ficou verde.

## Correção aplicada
<!-- O que foi alterado. Se o agente sugeriu alguma correção que você recusou, conte aqui. -->
- `loja/relatorio.py`: a data passou a ser calculada no fuso da loja, com
  `datetime.fromtimestamp(criado_em, tz=FUSO_DA_LOJA)`, sendo
  `FUSO_DA_LOJA = ZoneInfo("America/Fortaleza")` (fuso IANA da Paraíba: UTC−3, sem horário de
  verão).
- `requirements.txt`: adicionei `tzdata`, para o `zoneinfo` funcionar também em sistemas sem
  banco de fusos (como o Windows).
- Nada foi alterado em `tests/` nem no `ci.yml` para fazer o teste passar.

Alternativas avaliadas e descartadas:

- Definir `TZ: America/Sao_Paulo` no `ci.yml`: deixaria o CI verde, mas só mascara o bug. É
  mudar o ambiente para o teste passar, e o relatório continuaria errado em qualquer máquina
  fora de UTC−3.
- Usar um offset fixo, `timezone(timedelta(hours=-3))`: funciona hoje, mas ficaria errado se a
  regra de horário da região mudar. O fuso nomeado acompanha essas mudanças.

O agente acertou a causa na primeira análise.
