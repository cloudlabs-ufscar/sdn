# northd-parallel-build

Avaliação do paralelismo na construção de *logical flows* do `ovn-northd`
com *datapath groups* sempre ativos (item aberto no `TODO.rst` do OVN:
"ovn-northd parallel logical flow processing ... should be revisited").

O harness roda apenas **NB + SB + ovn-northd**, sem chassis, com os bancos em
RAM (`/dev/shm`). A carga é a topologia do `tutorial/ovn-benchmark.py` do
próprio OVN (estilo ovn-kubernetes), salva como snapshot do NB.

## Pré-requisitos

1. OVN compilado do código-fonte em `~/ovn` (ou defina `OVN_SRC`):
   ```
   sudo apt install -y build-essential autoconf automake libtool python3 libssl-dev libcap-ng-dev git numactl
   git clone https://github.com/ovn-org/ovn.git ~/ovn && cd ~/ovn && git submodule update --init
   (cd ovs && ./boot.sh && ./configure && make -j$(nproc))
   ./boot.sh && ./configure --with-ovs-source=$HOME/ovn/ovs && make -j$(nproc)
   ```
2. Anote o hash: `git -C ~/ovn log -1 --format='%h %ad' --date=short`.

## Execução

Teste rápido (VM pequena, ~5 min):
```
SIZES="50 100" THREADS="1 2 4" REPS=3 SU_SIZES="100" SU_THREADS="1 4" SU_REPS=2 \
  ./scripts/rodar-tudo.sh
```

Campanha completa (bare metal), exemplo com northd fixado nos núcleos de um
socket e os ovsdb-server em outro:
```
NORTHD_PREFIX="numactl --cpunodebind=0 --membind=0" \
DB_PREFIX="numactl --cpunodebind=1 --membind=1" \
SIZES="100 200 400 800" THREADS="1 2 4 8 16 32" REPS=10 \
SU_SIZES="400 800" SU_THREADS="1 4 16" SU_REPS=5 \
  ./scripts/rodar-tudo.sh
```
Rode dentro de `tmux`/`screen` para não depender da sessão SSH. Os resultados
ficam em `dados/<host>-<data>/`: `ambiente.txt`, `parametros.txt`, `*.csv`,
`correcao-n*/`, `resumo.md` e `log.txt`.

Etapas isoladas: `ETAPAS="recompute resumo" ./scripts/rodar-tudo.sh`.

## Experimentos

| Script | Pergunta | Como mede |
|---|---|---|
| `correcao.sh` | A SB com N threads é equivalente à serial? | Lista todos os flows (com o datapath), normaliza IDs dinâmicos e compara SHA-256, no 1º build e após recompute |
| `exp-recompute.sh` | Quanto as threads aceleram um recompute? (H1–H4) | `inc-engine/recompute` forçado; stopwatches dos nós `northd` (preparação), `lflow` (construção) e `dp_group` (sync com a SB) |
| `exp-startup.sh` | O 1º build após a partida usa as threads? | Northd sobe pausado (`--dry-run`), stopwatches ligados, `resume`; compara com um recompute seguinte |
| `exp-failover.sh` | O standby que assume usa as threads no 1º build? | Dois northd; mata o ativo; mede o 1º build do standby |

### Decisões de método (e por quê)

- **Recompute forçado**: trabalho completo e idêntico entre rodadas; é o caso
  real de partida, failover e falha de handler do I-P.
- **Validade**: cada linha registra quantas amostras cada stopwatch teve; só
  vale `= 1` (`resumo.py` descarta o resto e informa quantas).
- **Ordem alternada** das threads (crescente/decrescente) para que
  aquecimento de cache não favoreça um lado.
- **Recompute descartado após trocar threads**: ao passar de 1 para N>1, o
  northd entra em `STATE_INIT_HASH_SIZES` e o build seguinte é serial
  (dimensiona as tabelas hash). Sem descartar, a medição de 2 threads saía
  igual à serial (artefato observado em 04/12/2026).
- **SB estável antes de medir**: contagem de `Logical_Flow` igual duas vezes
  seguidas; evita medir durante o commit inicial.
- **Steal de CPU** registrado por medição (relevante em VM).
- **Resolução**: stopwatches em ms inteiros; use tamanhos com recompute de
  dezenas de ms ou mais.

### Limitações conhecidas

- `t_ready_ms` (startup) é aproximado: inclui o intervalo de amostragem da
  contagem da SB.
- A normalização da correção cobre `ecmp_reply_port` (tunnel key). Se outra
  topologia expuser outro ID dinâmico, `correcao.sh` acusa divergência e
  salva os diffs; acrescente o padrão em `NORMALIZE`.
- Uma única forma de topologia (ovn-benchmark). Variações limitadas via
  `gen-snapshots.sh "N" "-p PORTAS -v VIPS -B BACKENDS"`.

## Estrutura

```
scripts/
  env.sh, lib.sh           configuração e funções comuns
  lab-up.sh, lab-down.sh   sobe/derruba o lab (NB+SB+northd)
  gen-snapshots.sh         gera snapshots/nb-n<N>.db
  correcao.sh              checagem de equivalência
  exp-*.sh                 experimentos
  coleta-ambiente.sh       hardware/software da máquina
  resumo.py                tabelas (mediana [q1-q3]) a partir dos CSVs
  rodar-tudo.sh            campanha completa
snapshots/                 NB salvos + SHA256SUMS + params.txt
dados/                     uma pasta por campanha
```
