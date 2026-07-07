FROM alpine:3.21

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
RUN adduser -D -s /bin/bash student \
    && echo "student:student" | chpasswd

# Configure SSH
RUN ssh-keygen -A \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication.*/PubkeyAuthentication yes/' /etc/ssh/sshd_config

# Create SSH directory for student user
RUN mkdir -p /home/student/.ssh \
    && chown -R student:student /home/student/.ssh \
    && chmod 700 /home/student/.ssh

# Add a welcome message
RUN echo 'fastfetch' >> /home/student/.profile \
    && echo 'echo ""' >> /home/student/.profile \
    && echo 'echo "Welcome to the Lab Environment!"' >> /home/student/.profile \
    && echo 'echo ""' >> /home/student/.profile \
    && touch /home/student/.hushlogin

EXPOSE 22

CMD ["/usr/sbin/sshd", "-D", "-e"]
