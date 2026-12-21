# Wazuh agents system in Docker for Forti

Monitoriza varios FortiGate con Wazuh **como agentes independientes**, aunque los FortiGate no admitan instalar el agente.

Cuando varios FortiGate envían syslog directamente al manager, todos sus eventos llegan como `agent.id: 000` y no se pueden agrupar por cliente. Este sistema levanta **un contenedor por FortiGate**: cada uno recibe el syslog de su equipo en un puerto propio y lo reenvía al manager con su propio agente Wazuh. Así cada FortiGate aparece como un agente distinto, con su propio nombre, y desde la interfaz web de Wazuh se agrupan por cliente como cualquier otro agente.

```
FortiGate A ──syslog:5141──▶ [contenedor forti-a: rsyslog + agente Wazuh] ──┐
FortiGate B ──syslog:5142──▶ [contenedor forti-b: rsyslog + agente Wazuh] ──┼──1514/1515──▶ Wazuh manager
FortiGate C ──syslog:5143──▶ [contenedor forti-c: rsyslog + agente Wazuh] ──┘
```

Todo se administra con el comando **`forti-agent`**.

## Requisitos

- Ubuntu (u otra distribución Linux) con **Docker** y el plugin **docker compose v2**.
- Conectividad desde este servidor al manager de Wazuh en los puertos **1514/tcp** y **1515/tcp**.
- Conectividad desde cada FortiGate a este servidor en su puerto asignado (rango **5140–5299**, UDP o TCP).
- La versión de Wazuh del agente debe coincidir con la del manager.

## Instalación (una vez por servidor)

```bash
git clone https://github.com/davielsant/wazuh-agents-docker-forti.git
cd wazuh-agents-docker-forti
sudo ./install.sh
sudo forti-agent init
```

`init` pide solo dos datos:

| Dato | Ejemplo |
|---|---|
| IP o hostname del manager de Wazuh | `172.31.27.50` |
| Versión de Wazuh (igual a la del manager) | `4.14.7` |

Todo lo demás usa los valores por defecto de Wazuh:

| Parámetro | Valor |
|---|---|
| Puerto del manager | `1514` |
| Protocolo | `tcp` |
| Puerto de inscripción | `1515`, sin contraseña |

La IP de este servidor se detecta automáticamente; solo se usa para mostrar la configuración que se aplica en el FortiGate.

`init` comprueba la conexión con el manager, guarda la configuración en `.env` y construye la imagen Docker. Puede volver a ejecutarse para cambiar la IP del manager o la versión; después ejecute `sudo forti-agent upgrade` para aplicarlo a las instancias existentes.

## Alta de un FortiGate

**1. Dé de alta el FortiGate:**

```
$ sudo forti-agent add
Nuevo FortiGate
Nombre del Forti (minúsculas, números y guiones): acme-lima
Puerto [5141]:

  Agente: acme-lima   Puerto: 5141 (udp/tcp)
¿Crear? [s/N]: s
✔ Contenedor forti-acme-lima iniciado
Esperando inscripción en el manager.....
✔ Agente inscrito y conectado (ID 012, grupo 'default')
  Asígnele su grupo desde la interfaz web de Wazuh.

Configuración para el FortiGate 'acme-lima':
config log syslogd setting
    set status enable
    set server "172.31.27.51"
    set port 5141
    ...
```

**2. Aplique en el FortiGate** la configuración mostrada (también disponible con `forti-agent show-config acme-lima`).

**3. Asigne el agente a su grupo** desde la interfaz web de Wazuh (ver la sección siguiente).

También funciona sin preguntas, para automatizar (sin `--port` usa el puerto sugerido):

```bash
sudo forti-agent add --name acme-lima -y
```

Reglas:
- **Nombre**: minúsculas, números y guiones (máx. 40). Es a la vez el nombre de la instancia y del agente en Wazuh, por lo que no debe existir ya en el manager.
- **Puerto**: se sugiere el siguiente libre del rango. Se rechaza si ya lo usa otra instancia o cualquier otro servicio del servidor.

Cada evento lleva además la etiqueta `agent.labels.device.type: fortigate`.

## Asignar el agente a un grupo

`forti-agent` no gestiona grupos: todos los FortiGate se inscriben en el grupo `default` y se organizan después desde la interfaz web de Wazuh, igual que cualquier otro agente:

1. Menú ☰ → **Agents management** → **Groups**.
2. Cree el grupo si no existe (por ejemplo, uno por cliente).
3. Abra el grupo → **Manage agents** → añada el agente (por ejemplo `acme-lima`).

Tenga en cuenta:
- La asignación se conserva al reiniciar o recrear el contenedor (`upgrade`), porque el agente guarda su clave en el volumen `keys` y no se vuelve a inscribir.
- Si da de baja un FortiGate y lo vuelve a dar de alta, tendrá un ID nuevo y habrá que asignarle de nuevo su grupo.
- La configuración centralizada del grupo (`agent.conf`) se aplica también dentro del contenedor. Para los grupos de FortiGate déjela vacía: módulos como FIM, SCA o comandos remotos no tienen sentido en estos agentes.

## Baja de un FortiGate

```bash
sudo forti-agent remove acme-lima
```

Pide escribir el nombre para confirmar y elimina contenedor, red, volúmenes (logs y clave del agente) y carpeta de la instancia; el puerto queda libre. **El agente sigue registrado en Wazuh**: elimínelo desde la interfaz web (Agents management → seleccionar el agente → eliminar) o en el manager con el comando que muestra `remove`:

```bash
# en el manager de Wazuh
/var/ossec/bin/manage_agents -r <ID>
```

## Otros comandos

| Comando | Descripción |
|---|---|
| `forti-agent list` | Instancias con puerto, estado del contenedor, ID y conexión del agente y último log recibido |
| `forti-agent status <nombre>` | Detalle de una instancia, últimos mensajes del agente y últimos logs recibidos |
| `forti-agent logs <nombre> [--agent\|--syslog] [-f]` | Logs del contenedor, del agente Wazuh o del syslog recibido |
| `forti-agent show-config <nombre>` | Configuración a aplicar en el FortiGate |
| `forti-agent upgrade` | Cambia la versión de Wazuh, reconstruye la imagen y recrea todas las instancias |

Todas las altas, bajas y cambios quedan registrados en `/var/log/forti-agent.log`.

## Cómo funciona

- Una sola imagen `forti-agent:<versión>` (Ubuntu 22.04 + rsyslog + agente Wazuh) compartida por todas las instancias.
- Cada instancia es un proyecto `docker compose` llamado `forti-<nombre>` con:
  - contenedor `forti-<nombre>`, que escucha en `<puerto>` UDP y TCP;
  - volumen `forti-<nombre>_logs` con los logs recibidos en `/var/log/remote/<nombre>/AAAA-MM-DD.log`, que el agente lee y envía al manager;
  - volumen `forti-<nombre>_keys` con la clave del agente, para que al recrear el contenedor (por ejemplo en un `upgrade`) no se vuelva a inscribir ni se rechace por nombre duplicado.
- **Retención**: cada hora se borran los logs locales con más de `LOG_RETENTION_DAYS` días (2 por defecto). Los eventos ya enviados quedan en Wazuh; el disco local solo hace de búfer.
- Configuración:
  - `.env` — global (manager, versión, IP del servidor, rango de puertos, retención). Ver `.env.example`.
  - `instances/<nombre>/.env` — por FortiGate (puerto, nombre, etiquetas).
  - Ninguno de los dos se sube al repositorio.

## Configuración del FortiGate

`forti-agent show-config <nombre>` genera:

```
config log syslogd setting
    set status enable
    set server "<IP_DEL_SERVIDOR>"
    set port <PUERTO>
    set mode udp
    set facility local7
    set format default
end
config log syslogd filter
    set severity information
end
```

- Para TCP use `set mode reliable`.
- Mantenga `set format default`: es el formato que reconocen los decoders de FortiGate incluidos en Wazuh.
- Si `syslogd` ya está en uso (por ejemplo, por FortiAnalyzer), use `syslogd2`, `syslogd3` o `syslogd4`.

## Seguridad

- El syslog viaja **sin cifrar**. Si los FortiGate envían por Internet, use una VPN o un enlace privado.
- Cada contenedor acepta syslog de cualquier origen en su puerto. Restrinja en el firewall perimetral cada puerto a la IP de su FortiGate.

## Pruebas sin FortiGate

```bash
python3 test/send_syslog.py --host 127.0.0.1 --port 5141 --count 5
forti-agent logs acme-lima --syslog
```

`test/` incluye además un decoder y reglas de ejemplo para el manager (`decoder_test_syslog.xml`, `rules_test_syslog.xml`).

## Solución de problemas

| Síntoma | Causa probable |
|---|---|
| `Duplicate agent name` | Ya existe un agente con ese nombre en el manager: elimínelo o use otro nombre |
| `Invalid password` | El manager exige contraseña de inscripción; este sistema usa la inscripción por defecto, sin contraseña |
| El agente no conecta | Revise conectividad a 1514/1515 y que la versión coincida con la del manager |
| `ULTIMO_LOG` vacío | El FortiGate no envía o un firewall bloquea el puerto: `tcpdump -ni any port <puerto>` |
