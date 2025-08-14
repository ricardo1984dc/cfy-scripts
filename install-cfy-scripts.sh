#!/bin/bash
set -e

REPO_NAME="cfy-scripts"
INSTALL_DIR="/opt/${REPO_NAME}"
CRON_FILE="/etc/cron.d/update-${REPO_NAME}"
CFG_DIR="/etc/cfy-cfg"
ENV_FILE="${CFG_DIR}/branch.env"

echo "=== Instalação inicial do ${REPO_NAME} ==="

# Cria diretório de configuração
mkdir -p "$CFG_DIR"

# Salva branch padrão no .env
echo "BRANCH=main" > "$ENV_FILE"

# Solicita credenciais AWS
read -p "AWS Access Key ID: " AWS_ACCESS_KEY_ID
read -p "AWS Secret Access Key: " AWS_SECRET_ACCESS_KEY
read -p "AWS Region (ex: sa-east-1): " AWS_REGION

# Instala dependências
echo "[1/5] Instalando pacotes..."
apt update -y
apt install -y unzip curl git python3-boto3 python3-psutil python3-tz

# Instala AWS CLI v2
echo "[2/5] Instalando AWS CLI..."
if ! command -v aws &>/dev/null; then
    curl -s "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "/tmp/awscliv2.zip"
    unzip -q /tmp/awscliv2.zip -d /tmp
    /tmp/aws/install
fi

# Configura AWS CLI
echo "[3/5] Configurando AWS CLI..."
aws configure set aws_access_key_id "${AWS_ACCESS_KEY_ID}"
aws configure set aws_secret_access_key "${AWS_SECRET_ACCESS_KEY}"
aws configure set region "${AWS_REGION}"

# Configura Git para CodeCommit
echo "[4/5] Configurando Git..."
git config --global credential.helper '!aws codecommit credential-helper $@'
git config --global credential.UseHttpPath true

# Clona repositório (branch main)
echo "[5/5] Clonando repositório..."
REPO_URL="https://git-codecommit.${AWS_REGION}.amazonaws.com/v1/repos/${REPO_NAME}"
if [ -d "${INSTALL_DIR}/.git" ]; then
    git -C "${INSTALL_DIR}" fetch origin
    git -C "${INSTALL_DIR}" checkout "main"
    git -C "${INSTALL_DIR}" reset --hard "origin/main"
else
    git clone -b "main" "${REPO_URL}" "${INSTALL_DIR}"
fi

# Configura cron
echo "Configurando cron..."
cat << EOF > "${CRON_FILE}"
*/30 * * * * root ${INSTALL_DIR}/update-cfy-scripts.sh >> /var/log/cfy-update-scripts.log 2>&1
EOF
chmod 644 "${CRON_FILE}"

echo "Instalação concluída!"
echo "Para trocar a branch, edite o arquivo: ${ENV_FILE}"
