FROM alpine:3.21

# Branding configuration (override with --build-arg)
ARG WELCOME_MESSAGE="Welcome to Tortilla - The Ultimate Learning Shell"

# SSH user configuration (override with --build-arg)
ARG SSH_USER=student
ARG SSH_PASSWORD=student

# Install OpenSSH and useful tools
RUN apk add --no-cache \
    openssh \
    bash \
    curl \
    vim \
    jq \
    htop \
    fastfetch \
    && rm -rf /var/cache/apk/*

# Create test user
RUN adduser -D -s /bin/bash ${SSH_USER} \
    && echo "${SSH_USER}:${SSH_PASSWORD}" | chpasswd

# Configure SSH
RUN ssh-keygen -A \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Create SSH directory for user
RUN mkdir -p /home/${SSH_USER}/.ssh \
    && chown -R ${SSH_USER}:${SSH_USER} /home/${SSH_USER}/.ssh \
    && chmod 700 /home/${SSH_USER}/.ssh

# Create fastfetch directory
RUN mkdir -p /etc/fastfetch

# Copy custom logo if provided, otherwise use default
COPY logo.txt* /tmp/
RUN if [ -f /tmp/logo.txt ]; then \
        mv /tmp/logo.txt /etc/fastfetch/logo.txt; \
    else \
        echo 'ICAgICAgICAgICAgICAgICAgICAgJSUlQAogICAgICAgICAgICUlIyMlJSUlJSUjKisrKiMjJSUlCiAgICAgICAgJSUjKiMqLTo6Ojo6Ojo6Oj0qIysrPT0jJQogICAgICAlKj0qKjo6Ojo6Ojo6Ojo6OjotLTorJSMlPSslJQogICAgICUlKyM6OiMrOjo6Ojo6Ojo6Ojo6LS0tLSUlIys9KyUKICAgJSUrKis6Ojo6OiotOjo6Ojo6Ojo6Oi0tLS06IysrKz0lJSUKICBAIz0qIzo6LS06Ojo6Ojo6Ojo6Ojo6Oi0tLS0tPSUlJSsjPSolCiAgQCMrIzo6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS09JSojKiUrIyUKICAgJSsjOjo6Ojo6Ojo6Ojo6Ojo6Ojo6Oi0tLS0tLS0qIyUqKyotJQogICAlKyM6Ojo6Ojo6Ojo6Ojo6Ojo6Ojo6LS0tLS0tLTojKj0jKy0jCiAgICAlJSstLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0jKyMrPSUKICAgICAgQCUjKioqKioqKioqKioqKioqKioqKioqKioqKislJSMlCg==' | base64 -d > /etc/fastfetch/logo.txt; \
    fi

# Configure fastfetch (supports mounted logo at /etc/fastfetch-logo.txt)
RUN cat > /etc/fastfetch/config.jsonc << 'EOF'
{
  "logo": { "source": "/etc/fastfetch/logo.txt", "type": "file", "padding": { "left": 2 } },
  "display": { "separator": " -> " },
  "modules": [ "title", "separator", "os", "kernel", "uptime", "cpu", "memory", "disk", "localip" ]
}
EOF

# Create entrypoint script that handles runtime logo
RUN cat > /usr/local/bin/entrypoint.sh << 'ENTRY'
#!/bin/sh
# Use mounted logo if available, otherwise keep default
if [ -f /etc/fastfetch-logo.txt ]; then
    cp /etc/fastfetch-logo.txt /etc/fastfetch/logo.txt
fi
exec "$@"
ENTRY
RUN chmod +x /usr/local/bin/entrypoint.sh

# Add welcome message with fastfetch
RUN echo 'fastfetch --config /etc/fastfetch/config.jsonc 2>/dev/null' >> /home/${SSH_USER}/.profile \
    && echo 'echo ""' >> /home/${SSH_USER}/.profile \
    && echo "echo \"${WELCOME_MESSAGE}\"" >> /home/${SSH_USER}/.profile \
    && echo 'echo ""' >> /home/${SSH_USER}/.profile \
    && touch /home/${SSH_USER}/.hushlogin

EXPOSE 22

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/sbin/sshd", "-D", "-e"]
