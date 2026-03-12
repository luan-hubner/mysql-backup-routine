# MySQL Backup Routine

Script em Bash para automatizar backups de bancos de dados MySQL/MariaDB com compressão, log e limpeza automática de arquivos antigos.

---

## Sumário

- [Pré-requisitos](#pré-requisitos)
- [Configurando o `.my.cnf`](#configurando-o-mycnf)
- [Configurando o script](#configurando-o-script)
- [O que cada bloco faz](#o-que-cada-bloco-faz)
- [Como executar](#como-executar)
- [Agendando com Cron](#agendando-com-cron)

---

## Pré-requisitos

- `bash`
- `mysqldump` (instalado junto com o cliente MySQL/MariaDB)
- `gzip`

---

## Configurando o `.my.cnf`

O arquivo `.my.cnf` armazena as credenciais do MySQL de forma segura, evitando que senhas sejam expostas na linha de comando ou em variáveis de ambiente.

### Estrutura do arquivo

Crie o arquivo em `~/.my.cnf` com o seguinte conteúdo:

```ini
# grupo personalizado usado no script (sufixo _local)
[client_local]
user=
password=
host=
port=
```

> O script utiliza a flag `--defaults-group-suffix=_local`, que faz o `mysqldump` ler o grupo `[client_local]` do `.my.cnf`. Isso permite usar credenciais diferentes por contexto.

### Protegendo o arquivo

Restrinja as permissões para que apenas o seu usuário possa ler o arquivo:

```bash
chmod 600 ~/.my.cnf
```

Verifique se as permissões estão corretas:

```bash
ls -la ~/.my.cnf
# -rw------- 1 seu_usuario seu_usuario ... .my.cnf
```

---

## Configurando o script

Edite as variáveis no bloco de configuração no início do `backups.sh`:

```bash
MYCNF="/home/your_user/.my.cnf"       # caminho para o arquivo de credenciais
BACKUP_ROOT="/home/your_user/backups" # diretório raiz onde os backups serão salvos
LOG_FILE="$BACKUP_ROOT/backup.log"    # arquivo de log
```

Adicione os bancos de dados que deseja fazer backup no array `DATABASES`:

```bash
DATABASES=(
  "banco_um"
  "banco_dois"
  "banco_tres"
)
```

---

## O que cada bloco faz

### Configuração inicial

```bash
MYCNF="/home/your_user/.my.cnf"
BACKUP_ROOT="/home/your_user/backups"
LOG_FILE="$BACKUP_ROOT/backup.log"
```

Define os caminhos utilizados pelo script: arquivo de credenciais, diretório de backups e arquivo de log.

---

### Definição de datas e diretório de destino

```bash
DATE_FOLDER=$(date +"%d%m%Y")
TIME_STAMP=$(date +"%d%m%Y_%H%M")
BACKUP_DIR="$BACKUP_ROOT/${DATE_FOLDER}"
mkdir -p "$BACKUP_DIR"
```

Cria um subdiretório com a data atual (ex: `12032026`) dentro do diretório de backups. Os arquivos gerados recebem um timestamp no nome para identificação única.

---

### Função de log

```bash
log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}
```

Registra mensagens com timestamp tanto no terminal quanto no arquivo de log (`backup.log`), usando `tee -a` para não sobrescrever entradas anteriores.

---

### Loop de backup

```bash
for DB in "${DATABASES[@]}"; do
  OUTPUT_FILE="$BACKUP_DIR/${DB}_${TIME_STAMP}.sql"

  mysqldump \
    --defaults-file="$MYCNF" \
    --defaults-group-suffix=_local \
    --single-transaction \
    --routines \
    --triggers \
    "$DB" > "$OUTPUT_FILE" 2>> "$LOG_FILE"
  ...
done
```

Para cada banco de dados listado no array `DATABASES`:

| Flag                      | Descrição                                                                             |
| ------------------------- | ------------------------------------------------------------------------------------- |
| `--defaults-file`         | Lê credenciais exclusivamente do `.my.cnf` informado                                  |
| `--defaults-group-suffix` | Usa o grupo `[client_local]` do `.my.cnf`                                             |
| `--single-transaction`    | Realiza o dump em uma única transação, sem bloquear tabelas (recomendado para InnoDB) |
| `--routines`              | Inclui stored procedures e functions no dump                                          |
| `--triggers`              | Inclui triggers no dump                                                               |

Erros do `mysqldump` são redirecionados para o arquivo de log com `2>> "$LOG_FILE"`.

---

### Compressão e contagem de resultado

```bash
if [ $? -eq 0 ]; then
  gzip "$OUTPUT_FILE"
  log "✅ $DB completed successfully → ${OUTPUT_FILE}.gz"
  ((SUCCESS++))
else
  log "❌ ERROR backing up $DB"
  rm -f "$OUTPUT_FILE"
  ((FAIL++))
fi
```

Se o `mysqldump` for bem-sucedido (ele pega essa informação através do $? que é o status do comando anterior), o arquivo `.sql` é comprimido com `gzip`, gerando um `.sql.gz`. Em caso de falha, o arquivo incompleto é removido. Contadores de sucesso e falha são incrementados para o resumo final.

---

### Limpeza de backups antigos

```bash
find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -mtime +30 -exec rm -rf {} \;
```

Remove subdiretórios com mais de 30 dias dentro do diretório de backups. Os parâmetros `mindepth 1` e `maxdepth 1` garantem que apenas pastas de primeiro nível sejam afetadas, protegendo o diretório raiz.

---

## Como executar

1. Torne o script executável:

```bash
chmod +x /caminho/para/backups.sh
```

2. Execute manualmente:

```bash
/caminho/para/backups.sh
```

---

## Agendando com Cron

Para executar o backup automaticamente todos os dias às **02:00**, abra o crontab do usuário:

```bash
crontab -e
```

Adicione a linha:

```cron
0 2 * * * /caminho/para/backups.sh >> /home/your_user/backups/backup.log 2>&1
```

### Exemplos de agendamentos

| Expressão Cron | Descrição                  |
| -------------- | -------------------------- |
| `0 2 * * *`    | Todo dia às 02:00          |
| `0 */6 * * *`  | A cada 6 horas             |
| `0 2 * * 0`    | Todo domingo às 02:00      |
| `0 2 1 * *`    | Todo dia 1 do mês às 02:00 |

### Detalhes finais

- Use sempre o **caminho absoluto** para o script.
- Certifique-se de que o usuário do cron tem permissão de leitura no `.my.cnf` e escrita no diretório de backups.
- Verifique o log após os primeiros agendamentos para confirmar que está funcionando corretamente.
