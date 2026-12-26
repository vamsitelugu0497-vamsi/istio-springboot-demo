FROM eclipse-temurin:21.0.13.1_2-jre
WORKDIR /app
COPY --chown=10001:10001 target/app.jar app.jar
USER 10001:10001
EXPOSE 8080
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=65", "-XX:ActiveProcessorCount=2", "-jar", "/app/app.jar"]
