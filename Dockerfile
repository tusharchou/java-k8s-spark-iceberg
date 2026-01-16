# Use the official Spark image with Java 17.
FROM apache/spark:3.5.3-java17

# Switch to root user to copy the file
USER root

# Copy the JAR to the canonical jars directory, which is on the classpath.
# The Spark entrypoint script will automatically add this to the classpath.
COPY target/java-spark-iceberg-1.0-SNAPSHOT.jar /opt/spark/jars/app.jar

# Switch back to the default user
USER 185



