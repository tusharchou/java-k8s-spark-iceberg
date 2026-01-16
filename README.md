# Local Spark, Iceberg & Kubernetes Development Environment

This project provides a fully automated local development environment for building and testing Spark applications with Apache Iceberg on Kubernetes. The entire lifecycle—from infrastructure setup to application deployment and teardown—is managed via a single `Makefile`.

## Prerequisites

Before you begin, ensure you have the following tools installed on your system. You can run `make install-prerequisites` to get OS-specific installation instructions.

- **Docker:** To build and manage container images.
- **Kind (Kubernetes in Docker):** To run a local Kubernetes cluster.
- **kubectl:** The Kubernetes command-line tool.
- **Helm:** The package manager for Kubernetes.
- **Maven:** To build the Java application.
- **Java 17:** As required by the project.

## Makefile Usage

The `Makefile` is designed to be the single entry point for all development and operational tasks. Below are the available commands.

### `make install-prerequisites`

This command **does not install software automatically**. Instead, it detects your operating system and prints a helpful guide on how to install the required tools yourself. This is a safe way to ensure you have control over your system's configuration.

### `make check-prerequisites`

This command verifies that all required command-line tools (Docker, Kind, kubectl, Helm, Maven, and Java 17) are installed and available in your system's PATH.

**Note:** This check is automatically run by the `setup-cluster` and `build` targets.

### `make setup-cluster`

This command provisions the entire local Kubernetes infrastructure. It is idempotent and can be run safely multiple times.

**Actions:**
1.  Creates a **Kind cluster** named `spark-local` if it doesn't already exist.
2.  Adds the necessary Helm repositories for the Spark Operator and SeaweedFS.
3.  Installs the **Spark Operator** in its own `spark-operator` namespace.
4.  Creates a `spark` ServiceAccount and a ClusterRoleBinding in the `default` namespace to grant your Spark jobs permission to create pods.
5.  Installs **SeaweedFS** to act as a local, open-source S3-compatible object store. The `warehouse` bucket for Iceberg tables is created automatically.

### `make build`

This command builds your Spark application and packages it into a Docker image.

**Actions:**
1.  Runs `mvn clean package -DskipTests` to compile the Java code and create an Uber JAR.
2.  Runs `docker build` to create a Docker image with the tag `local-spark-iceberg:latest`.

### `make install`

This command compiles your code, runs tests, and installs the resulting artifact into your local Maven repository (`~/.m2/repository`). This is useful if other local projects depend on this one.

**Actions:**
1. Runs `mvn clean install`.



### `make load-image`

This command loads the locally built Docker image into your Kind cluster's nodes. This step is crucial as it makes the image available to Kubernetes without needing a remote container registry.

### `make deploy`

This command deploys your Spark application as a job on the Kubernetes cluster using a local Helm chart located at `./charts/spark-iceberg-job`.

**Actions:**
1.  Runs `helm upgrade --install` to either create or update the Spark application deployment.
2.  Passes the local image name (`local-spark-iceberg:latest`) to the Helm chart, ensuring the job uses your most recent build.

### `make all`

This is a convenience target that runs a typical development cycle in the correct order.

**Actions:**
1.  `make build`
2.  `make load-image`
3.  `make deploy`

### `make clean`

This command tears down the entire environment and cleans up local build artifacts.

**Actions:**
1.  Deletes the `spark-local` Kind cluster completely.
2.  Runs `mvn clean` to remove the `target` directory.

## Typical Development Workflow

1.  **First-Time Setup:**
    Initialize your complete local environment.
    ```sh
    make setup-cluster
    ```

2.  **Iterate on Code:**
    After making changes to your Java code, run the `all` command to build, load the new image, and redeploy your application.
    ```sh
    make all
    ```

3.  **Tear Down:**
    When you are finished with your development session, clean up all resources.
    ```sh
    make clean
    ```
