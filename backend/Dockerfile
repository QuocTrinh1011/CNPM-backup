# Stage 1: Build JAR
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn dependency:go-offline -B
COPY src ./src
RUN mvn package -DskipTests -B

# Stage 2: Run JAR (tối ưu RAM cho gói Free 512MB của Render)
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY --from=build /app/target/clothingstore-backend-*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["sh", "-c", "java -Xms128m -Xmx384m -Dserver.port=${PORT:-8080} -jar app.jar"]
