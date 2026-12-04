valores: mediana [q1-q3] em ms; speedup = mediana(threads mínimo) / mediana(threads)

### failover (1º build do standby ao assumir) — /home/ubuntu/sdn/projects/northd-parallel-build/dados/murilo-ovn-artigo-20261204-1606/failover.csv

| tag | thr | n | lflow no standby | t_active ms | 1º lflow ms | 1º dp_group ms | recompute seguinte lflow ms | razão 1º/seguinte |
|---|---|---|---|---|---|---|---|---|
| n100 | 1 | 2 | 0 | 294 [293-294] | 132 [130-134] | 49 [49-49] | 137 [136-138] | 0.96 |
| n100 | 4 | 2 | 0 | 294 [294-294] | 136 [136-137] | 50 [50-50] | 80 [78-81] | 1.72 |

### recompute — /home/ubuntu/sdn/projects/northd-parallel-build/dados/murilo-ovn-artigo-20261204-1606/recompute.csv  (válidas 18/18)

| tag | thr | lflows | n | northd ms | lflow ms | dp_group ms | total ms | speedup lflow | speedup total | RSS MB |
|---|---|---|---|---|---|---|---|---|---|---|
| n50 | 1 | 19037 | 3 | 13 [13-16] | 52 [52-52] | 19 [19-20] | 85 [84-88] | 1.00x | 1.00x | 130 |
| n50 | 2 | 19037 | 3 | 14 [12-14] | 35 [34-37] | 24 [22-26] | 73 [68-76] | 1.49x | 1.16x | 130 |
| n50 | 4 | 19037 | 3 | 12 [12-12] | 17 [17-18] | 26 [24-27] | 55 [54-56] | 3.06x | 1.55x | 129 |
| n100 | 1 | 47737 | 3 | 39 [37-39] | 140 [134-142] | 57 [56-58] | 236 [231-236] | 1.00x | 1.00x | 307 |
| n100 | 2 | 47737 | 3 | 35 [30-37] | 96 [90-96] | 61 [60-68] | 196 [181-201] | 1.46x | 1.20x | 307 |
| n100 | 4 | 47737 | 3 | 25 [25-25] | 51 [48-52] | 56 [55-57] | 130 [128-133] | 2.75x | 1.82x | 296 |

steal de CPU: mediana 0.00%, máximo 0.00%

### startup (1º build após a partida) — /home/ubuntu/sdn/projects/northd-parallel-build/dados/murilo-ovn-artigo-20261204-1606/startup.csv

| tag | thr | n | 1º lflow ms | 1º dp_group ms | recompute seguinte lflow ms | razão 1º/seguinte | t_ready ms | pico MB | amostras no 1º |
|---|---|---|---|---|---|---|---|---|---|
| n100 | 1 | 2 | 105 [104-106] | 208 [208-208] | 135 [132-138] | 0.78 | 9555 [9522-9588] | 286 | 1 |
| n100 | 4 | 2 | 107 [106-108] | 212 [210-214] | 44 [42-47] | 2.40 | 9645 [9611-9679] | 307 | 1 |
