FROM docker.n8n.io/n8nio/n8n:1.76.1

# Install Evolution API community node
RUN cd /usr/local/lib/node_modules/n8n && \
    npm install n8n-nodes-evolution-api@latest

# Entrypoint script: loads personality prompt from file, then starts n8n
COPY entrypoint.sh /home/node/entrypoint.sh
USER root
RUN chmod +x /home/node/entrypoint.sh
USER node
ENTRYPOINT ["/home/node/entrypoint.sh"]

# Set default environment variables
ENV N8N_DIAGNOSTICS_ENABLED=false
ENV N8N_PERSONALIZATION_ENABLED=false
ENV N8N_TEMPLATES_ENABLED=true
ENV EXECUTIONS_DATA_PRUNE=true
ENV EXECUTIONS_DATA_MAX_AGE=168
ENV N8N_COMMUNITY_PACKAGES_ALLOW_TOOL_USAGE=true
