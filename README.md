# Security Groups vs NACLs: lab "rompe y arregla" con Flow Logs

Lab reproducible para ver con datos reales la diferencia entre Security Groups (stateful) y Network ACLs (stateless) en una VPC. Rompes el acceso de tres formas, lees la firma de cada falla en VPC Flow Logs, comparas con Reachability Analyzer y terminas con CloudFront delante de la instancia.

Artículo completo: <https://dev.to/aws-builders/security-groups-vs-nacls-rompi-mi-vpc-tres-veces-para-ver-la-diferencia-en-flow-logs-4m4d>

![Arquitectura](diagrama/arquitectura-sg-vs-nacl.png)

## Contenido

| Carpeta o archivo | Qué tiene |
|---|---|
| `scripts/user-data.sh` | User data para Amazon Linux 2023: Apache y un chequeo de salida a internet cada minuto (timer de systemd) |
| `rules/security-group-final.json` | Estado final del Security Group (solo la prefix list de CloudFront) |
| `rules/network-acl-final.json` | Estado final de la NACL y qué regla quitar en cada escenario |
| `queries/flow-log-format.txt` | Formato custom de Flow Logs usado en el lab |
| `queries/*.logsinsights` | Queries de CloudWatch Logs Insights para ese formato |
| `tests/check.sh` | Verificaciones locales: sintaxis del script, JSON válidos y queries alineadas con el formato |
| `diagrama/` | Diagrama en PNG, SVG y JPG para dev.to |

## Flujo

1. El cliente hace `curl` a la instancia por el Internet Gateway.
2. La NACL evalúa la entrada y también la respuesta (stateless).
3. El Security Group evalúa solo la entrada; la respuesta sale sola (stateful).
4. La instancia llama cada minuto a `https://checkip.amazonaws.com` y escribe OK o FAIL en `egress.txt`.
5. En el paso final, CloudFront llega al origen por HTTP 80 desde la prefix list administrada.
6. VPC Flow Logs envía los registros a CloudWatch Logs.
7. Reachability Analyzer modela el camino desde el Internet Gateway hasta la ENI.

## Setup resumido (consola, us-east-1)

0. AWS Budget de USD 5.
1. **VPC and more**: `sgnacl-lab`, `10.0.0.0/16`, 1 AZ, 1 subnet pública, sin NAT ni endpoints.
2. Security Group `sgnacl-web-sg`: HTTP 80 desde My IP.
3. EC2 `sgnacl-web` t3.micro, Amazon Linux 2023, sin key pair, IP pública, user data de `scripts/user-data.sh`.
4. Flow Logs a nivel de VPC, intervalo de 1 minuto, log group `/sgnacl-lab/flowlogs`, formato de `queries/flow-log-format.txt`.
5. Escenario A: borra la regla HTTP del SG.
6. Escenario B: NACL `sgnacl-web-nacl` sin la regla outbound 110.
7. Escenario C: NACL sin la regla inbound 110.
8. CloudFront Pay as you go con origen HTTP 80 y el SG con la prefix list `com.amazonaws.global.cloudfront.origin-facing`.
9. Limpieza.

## Placeholders

| Placeholder | Dónde se obtiene | Dónde se reemplaza |
|---|---|---|
| `<PUBLIC_IP_INSTANCIA>` | Detalles de la instancia (Paso 3) | Comandos `curl` del artículo |
| `<DOMINIO>` | Distribución de CloudFront (Paso 8) | `curl` a CloudFront |
| `<CLOUDFRONT_PREFIX_LIST_ID>` | VPC, **Managed prefix lists**, `com.amazonaws.global.cloudfront.origin-facing` | `rules/security-group-final.json` |
| `<LINK_ARTICULO>` | URL del artículo publicado | Este README |

## Validación esperada

| Escenario | curl a la instancia | Chequeo de salida | Firma en Flow Logs |
|---|---|---|---|
| Base | 200 OK | OK | ACCEPT en ambos sentidos |
| A: SG sin regla HTTP | Timeout | Sin cambio | Solo `ingress REJECT`, flags 2 |
| B: NACL sin efímeros de salida | Timeout | OK | `ingress ACCEPT` y `egress REJECT` flags 18 |
| C: NACL sin efímeros de entrada | 200 OK | FAIL | `ingress REJECT` flags 18 desde el 443 |
| CloudFront | Timeout por IP, 200 por CloudFront | OK | No aplica |

Para correr las verificaciones locales:

```bash
bash tests/check.sh
```

## Limitaciones

- Todo se hace a mano en la consola; no hay plantilla de IaC.
- Una sola AZ y una sola subnet.
- HTTP entre CloudFront y el origen, solo apto para un lab.
- La prefix list de CloudFront admite cualquier distribución; en producción agrega un encabezado custom de origen o usa CloudFront VPC origins.
- Las queries de Logs Insights no se corrieron en la cuenta del lab.

## Limpieza

1. Deshabilita y borra la distribución de CloudFront.
2. Termina la instancia.
3. Borra el flow log y el log group `/sgnacl-lab/flowlogs`.
4. Borra los paths de Reachability Analyzer.
5. Borra la VPC (incluye subnet, route table, IGW, NACL y SG).
6. Borra el rol IAM que creó la consola para Flow Logs.
7. Opcional: borra el Budget.

## Licencia

MIT
