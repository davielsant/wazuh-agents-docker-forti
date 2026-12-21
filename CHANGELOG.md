# Changelog

## 1.0.0

Primera versión de *Wazuh agents system in Docker for Forti*.

### Añadido
- Comando `forti-agent` con `init`, `add`, `remove`, `list`, `status`, `logs`, `show-config` y `upgrade`.
- `init` solo pide la IP del manager y la versión de Wazuh; el resto usa los valores por defecto (1514/tcp, inscripción en 1515 sin contraseña).
- `install.sh` para instalar el comando en `/usr/local/bin`.
- Validación de nombre y puerto (rango 5140–5299, sin repetir y libre en el host).
- Espera y verificación de la inscripción del agente al dar de alta, con el motivo si el manager la rechaza.
- Generación de la configuración syslog para el FortiGate.
- Volumen `keys` que conserva la clave del agente al recrear el contenedor.
- Retención local de logs (`LOG_RETENTION_DAYS`, 2 días por defecto).
- Healthcheck del contenedor y rotación de logs de Docker.
- Registro de auditoría en `/var/log/forti-agent.log`.

### Cambiado
- Los logs recibidos se guardan por nombre de instancia (`/var/log/remote/<nombre>/`) en lugar de por hostname de syslog.
- Imagen `forti-agent:<versión>` y contenedores `forti-<nombre>`.
- La configuración de rsyslog va dentro de la imagen; ya no se monta por instancia.
- Documentación reescrita en español.

### Eliminado
- `spawn.sh` e `instances/example/` (sustituidos por `forti-agent` y `templates/`).
- Gestión de grupos (`WAZUH_AGENT_GROUP`): los agentes se inscriben en `default` y los grupos se asignan desde la interfaz web de Wazuh.
