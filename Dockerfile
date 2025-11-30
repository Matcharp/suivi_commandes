# Dockerfile pour PostgreSQL personnalisé
# Basé sur l'image officielle PostgreSQL 14 Alpine

FROM postgres:14-alpine

# Métadonnées
LABEL maintainer="Cabinet Dentaire Dr. Martin"
LABEL description="PostgreSQL database for supplier order tracking system"
LABEL version="1.0"

# Variables d'environnement par défaut
ENV POSTGRES_DB=suivi_commande \
    POSTGRES_USER=postgres \
    TZ=Europe/Paris

# Installation des outils supplémentaires
RUN apk add --no-cache \
    bash \
    curl \
    postgresql-contrib \
    && rm -rf /var/cache/apk/*

# Création des répertoires nécessaires
RUN mkdir -p /backups /scripts

# Copie des scripts SQL d'initialisation
COPY database/*.sql /docker-entrypoint-initdb.d/

# Copie des scripts de maintenance
COPY scripts/*.sh /scripts/
RUN chmod +x /scripts/*.sh

# Configuration PostgreSQL personnalisée
COPY config/postgresql.conf /etc/postgresql/postgresql.conf

# Port d'écoute
EXPOSE 5432

# Point de montage pour les données
VOLUME ["/var/lib/postgresql/data", "/backups"]

# Healthcheck
HEALTHCHECK --interval=10s --timeout=5s --retries=5 --start-period=30s \
  CMD pg_isready -U postgres -d suivi_commande || exit 1

# Commande de démarrage avec configuration personnalisée
CMD ["postgres", "-c", "config_file=/etc/postgresql/postgresql.conf"]
