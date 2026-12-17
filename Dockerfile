FROM alpine:3.25
ARG USERNAME=mamo

RUN apk update
RUN apk add nodejs bash curl fd ripgrep

RUN adduser -u 1000 -D ${USERNAME} -s /bin/bash
RUN echo 'export PATH=$PATH:$HOME/.local/bin' > /home/${USERNAME}/.bashrc
RUN chown -R ${USERNAME} /home/${USERNAME}

USER ${USERNAME}

RUN curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.42.0/install.sh | bash
RUN bash -c '. $HOME/.nvm/nvm.sh && nvm install 24'
RUN mkdir -p ~/.local/bin && mkdir -p ~/.pi/agent && ln -s ~/.pi/agent/bin/pi ~/.local/bin
RUN cat > ~/.pi/agent/auth.json <<'EOF'
{
    "llama.cpp": {
        "type": "api_key",
        "env": {
            "LLAMA_BASE_URL": "http://host.docker.internal:9931/v1"
        }
    }
}
EOF

WORKDIR /home/${USERNAME}
ENV PI_OFFLINE=1
ENTRYPOINT [ "/bin/bash" ]
