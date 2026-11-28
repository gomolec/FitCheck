
# Etap kompilacji
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build

WORKDIR /src

COPY FitCheck.Api/FitCheck.Api.csproj FitCheck.Api/
COPY FitCheck.Core/FitCheck.Core.csproj FitCheck.Core/
COPY FitCheck.Infrastructure/FitCheck.Infrastructure.csproj FitCheck.Infrastructure/

RUN dotnet restore FitCheck.Api/FitCheck.Api.csproj

COPY FitCheck.Api/ FitCheck.Api/
COPY FitCheck.Core/ FitCheck.Core/
COPY FitCheck.Infrastructure/ FitCheck.Infrastructure/

RUN dotnet publish FitCheck.Api/FitCheck.Api.csproj \
    -c Release \
    -o /app/publish \
    --no-restore

# Etap uruchomienia
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final

WORKDIR /app

COPY --from=build /app/publish .

EXPOSE 8080

ENV ASPNETCORE_HTTP_PORTS=8080

ENTRYPOINT ["dotnet", "FitCheck.Api.dll"]
