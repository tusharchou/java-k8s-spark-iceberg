# Makefile for Local Spark-Iceberg Development Environment

# ==============================================================================
# Variables
# ==============================================================================

# Kubernetes and Kind settings
CLUSTER_NAME   := spark-local
KUBECTL_CMD    := kubectl
KIND_CMD       := kind

# Docker image settings
IMAGE_NAME     := local-spark-iceberg
IMAGE_TAG      := latest

# Helm repositories and charts
SPARK_OPERATOR_REPO_URL  := https://kubeflow.github.io/spark-operator
SPARK_OPERATOR_CHART     := spark-operator/spark-operator
SPARK_OPERATOR_NAMESPACE := spark-operator

SEAWEEDFS_REPO_URL       := https://seaweedfs.github.io/seaweedfs/helm
SEAWEEDFS_CHART          := seaweedfs/seaweedfs
SEAWEEDFS_RELEASE_NAME   := seaweedfs
SEAWEEDFS_NAMESPACE      := default
SEAWEEDFS_BUCKET         := warehouse

# Maven command
MVN_CMD := mvn

# ==============================================================================
# Phony Targets - Ensures these commands run even if a file with the same name exists
# ==============================================================================
.PHONY: all setup-cluster build install load-image deploy clean check-prerequisites install-prerequisites install-spark-operator install-seaweedfs

# ==============================================================================
# PREREQUISITE CHECK
# ==============================================================================
.PHONY: check-prerequisites

check-prerequisites:
	@echo ">>> Checking for required tools..."
	@for tool in docker kind kubectl helm mvn; do \
		if ! command -v $$tool >/dev/null 2>&1; then \
			echo "Error: '$$tool' is not installed. Please install it first with 'make install-prerequisites'."; \
			exit 1; \
		fi \
	done
	@if ! java -version 2>&1 | grep -q "version \"17"; then \
		echo "Error: Java 17 is required. Please check your Java installation or install with 'make install-prerequisites'."; \
		java -version; \
		exit 1; \
	fi
	@echo ">>> All required tools are installed."

install-prerequisites:
	@echo ">>> Providing instructions to install prerequisites..."
	@echo "This command does not install software automatically. Please follow the instructions for your OS."
	@echo "-----------------------------------------------------------------"
	@case "`uname`" in \
		"Darwin") \
			echo ">>> macOS instructions (using Homebrew):"; \
			echo ""; \
			echo "1. Install Docker Desktop for Mac: https://www.docker.com/products/docker-desktop"; \
			echo "   (Ensure Docker is running after installation)."; \
			echo ""; \
			echo "2. Install command-line tools with Homebrew:"; \
			echo "   brew install openjdk@17 kind helm kubernetes-cli maven"; \
			echo ""; \
			echo "3. Add Java 17 to your PATH:"; \
			echo '   echo '\''export PATH="/opt/homebrew/opt/openjdk@17/bin:$$PATH"'\'' >> ~/.zshrc'; \
			echo "   source ~/.zshrc"; \
			echo ""; \
			;; \
		"Linux") \
			echo ">>> Linux instructions (Debian/Ubuntu example):"; \
			echo ""; \
			echo "1. Install Docker Engine:"; \
			echo "   - Follow the official guide: https://docs.docker.com/engine/install/ubuntu/"; \
			echo "   - Follow post-install steps: https://docs.docker.com/engine/install/linux-postinstall/"; \
			echo ""; \
			echo "2. Install Java 17 (recommended via SDKMAN):"; \
			echo "   - Install SDKMAN: curl -s 'https://get.sdkman.io' | bash"; \
			echo "   - source '$$HOME/.sdkman/bin/sdkman-init.sh'"; \
			echo "   - sdk install java 17.0.10-tem"; \
			echo ""; \
			echo "3. Install other tools:"; \
			echo "   sudo apt-get update && sudo apt-get install -y maven"; \
			echo "   - For kubectl, kind, and helm, follow their official installation guides:"; \
			echo "     - kubectl: https://kubernetes.io/docs/tasks/tools/install-kubectl-linux/"; \
			echo "     - kind: https://kind.sigs.k8s.io/docs/user/quick-start/#installation"; \
			echo "     - helm: https://helm.sh/docs/intro/install/"; \
			echo ""; \
			;; \
		*) \
			echo ">>> Unsupported OS. Please install the following tools manually:"; \
			echo "    - Docker, Java 17, Maven, Kind, Kubectl, Helm"; \
			;; \
	esac
	@echo "-----------------------------------------------------------------"
	@echo "After installation, please start a new terminal session."


# ==============================================================================
# Main Targets
# ==============================================================================

all: build load-image deploy

# ------------------------------------------------------------------------------
# setup-cluster: Creates the full local Kubernetes environment.
# ------------------------------------------------------------------------------
setup-cluster: check-prerequisites
	@# Check if Kind cluster already exists
	@if [ "`$(KIND_CMD) get clusters | grep $(CLUSTER_NAME)`" = "" ]; then \
		echo ">>> Creating Kind cluster '$(CLUSTER_NAME)'..."; \
		$(KIND_CMD) create cluster --name $(CLUSTER_NAME); \
	else \
		echo ">>> Kind cluster '$(CLUSTER_NAME)' already exists."; \
	fi
	@echo "\n>>> Installing Spark Operator..."
	@$(MAKE) install-spark-operator
	@echo "\n>>> Creating Spark Service Account and ClusterRoleBinding..."
	@$(KUBECTL_CMD) create serviceaccount spark --namespace=default || echo "ServiceAccount 'spark' already exists."
	@$(KUBECTL_CMD) create clusterrolebinding spark-role --clusterrole=edit --serviceaccount=default:spark --namespace=default || echo "ClusterRoleBinding 'spark-role' already exists."
	@echo "\n>>> Installing SeaweedFS..."
	@$(MAKE) install-seaweedfs
	@echo "\n>>> Cluster setup complete."

# ------------------------------------------------------------------------------
# build: Builds the Java application JAR and the Docker image.
# ------------------------------------------------------------------------------
build: check-prerequisites
	@echo ">>> Building Uber JAR with Maven..."
	$(MVN_CMD) clean package -DskipTests
	@echo "\n>>> Building Docker image '$(IMAGE_NAME):$(IMAGE_TAG)'..."
	docker build -t $(IMAGE_NAME):$(IMAGE_TAG) .

# ------------------------------------------------------------------------------
# install: Installs the Java application artifact to the local Maven repository.
# ------------------------------------------------------------------------------
install:
	@echo ">>> Installing artifact to local Maven repository..."
	$(MVN_CMD) clean install

# ------------------------------------------------------------------------------
# load-image: Loads the Docker image into the Kind cluster.
# ------------------------------------------------------------------------------
load-image:
	@echo ">>> Loading Docker image '$(IMAGE_NAME):$(IMAGE_TAG)' into Kind cluster..."
	$(KIND_CMD) load docker-image $(IMAGE_NAME):$(IMAGE_TAG) --name $(CLUSTER_NAME)

# ------------------------------------------------------------------------------
# deploy: Deploys the Spark application using the local Helm chart.
# ------------------------------------------------------------------------------
deploy:
	@echo ">>> Deploying Spark job with Helm..."
	helm upgrade --install spark-iceberg-job ./charts/spark-iceberg-job \
		--set image.repository=$(IMAGE_NAME) \
		--set image.tag=$(IMAGE_TAG)

# ------------------------------------------------------------------------------
# clean: Deletes the Kind cluster and cleans Maven artifacts.
# ------------------------------------------------------------------------------
clean:
	@echo ">>> Deleting Kind cluster '$(CLUSTER_NAME)'..."
	$(KIND_CMD) delete cluster --name $(CLUSTER_NAME)
	@echo "\n>>> Cleaning Maven project..."
	$(MVN_CMD) clean

# ==============================================================================
# Helper Targets (Internal use for 'setup-cluster')
# ==============================================================================

# ------------------------------------------------------------------------------
# install-spark-operator: Installs the Spark Operator via Helm.
# ------------------------------------------------------------------------------
install-spark-operator:
	@echo "Adding Spark Operator Helm repo..."
	helm repo add spark-operator $(SPARK_OPERATOR_REPO_URL) || echo "Repo already added."
	helm repo update
	@echo "Installing Spark Operator chart..."
	helm upgrade --install spark-operator $(SPARK_OPERATOR_CHART) \
		--namespace $(SPARK_OPERATOR_NAMESPACE) \
		--create-namespace \
		--wait

# ------------------------------------------------------------------------------
# install-seaweedfs: Installs SeaweedFS to act as a local S3-compatible store.
# ------------------------------------------------------------------------------
install-seaweedfs:
	@echo "Adding SeaweedFS Helm repo..."
	helm repo add seaweedfs $(SEAWEEDFS_REPO_URL) || echo "Repo already added."
	helm repo update
	@echo "Installing SeaweedFS chart in all-in-one mode..."
	helm upgrade --install $(SEAWEEDFS_RELEASE_NAME) $(SEAWEEDFS_CHART) \
		--namespace $(SEAWEEDFS_NAMESPACE) \
		--set allInOne.enabled=true \
		--set allInOne.replicas=1 \
		--set allInOne.s3.enabled=true \
		--set "allInOne.s3.createBuckets[0].name=$(SEAWEEDFS_BUCKET)" \
		--set master.enabled=false \
		--set volume.enabled=false \
		--set filer.enabled=false \
		--set s3.enabled=false \
		--wait
