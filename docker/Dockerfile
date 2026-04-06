# Use official Jenkins image as base
FROM jenkins/jenkins:2.462

USER root

# Install additional tools
RUN apt-get update && apt-get install -y \
    docker.io \
    docker-compose \
    python3 \
    python3-pip \
    git \
    wget \
    curl \
    jq \
    unzip \
    zip \
    gettext \
    && rm -rf /var/lib/apt/lists/*

# Install AWS CLI
RUN pip3 install awscli boto3 --no-cache-dir

# Install Terraform
RUN wget https://releases.hashicorp.com/terraform/1.6.0/terraform_1.6.0_linux_amd64.zip && \
    unzip terraform_1.6.0_linux_amd64.zip && \
    mv terraform /usr/local/bin/ && \
    rm terraform_1.6.0_linux_amd64.zip

# Install Ansible
RUN pip3 install ansible --no-cache-dir

# Install kubectl
RUN curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && \
    install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && \
    rm kubectl

# Revert to jenkins user
USER jenkins

# Install Jenkins plugins from file
COPY --chown=jenkins:jenkins plugins.txt /usr/share/jenkins/plugins.txt
RUN jenkins-plugin-cli -f /usr/share/jenkins/plugins.txt

# Copy Jenkins configuration
COPY --chown=jenkins:jenkins jenkins.yaml /usr/share/jenkins/ref/jenkins.yaml

# Environment variables for JCasC
ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/ref/jenkins.yaml

# Expose ports
EXPOSE 8080
EXPOSE 50000

# Set entrypoint
ENTRYPOINT ["/sbin/tini", "--", "/usr/local/bin/jenkins.sh"]
