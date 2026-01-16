package com.example.iceberg;

import org.apache.spark.sql.SparkSession;
import org.apache.spark.sql.Dataset;
import org.apache.spark.sql.Row;

public class App {
    public static void main(String[] args) {
        System.out.println("Starting Iceberg Job...");

        SparkSession spark = SparkSession.builder()
                .appName("Iceberg Local App")
                // Configs for SeaweedFS (S3) - We will refine these later for K8s
                .config("spark.hadoop.fs.s3a.endpoint", "http://seaweedfs-s3.default.svc.cluster.local:8333")
                .config("spark.hadoop.fs.s3a.access.key", "admin")
                .config("spark.hadoop.fs.s3a.secret.key", "admin")
                .config("spark.hadoop.fs.s3a.path.style.access", "true")
                .getOrCreate();

        // Simple Test
        Dataset<Row> df = spark.range(10).toDF("id");
        df.show();

        spark.stop();
    }
}
