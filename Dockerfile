FROM alpine:3.25

RUN apk update
RUN apk add bash curl fd ripgrep git

RUN adduser -u 1000 -D piuser -s /bin/bash
RUN echo 'export PATH=$PATH:$HOME/.local/bin' > /home/piuser/.bashrc
RUN chown -R piuser /home/piuser

USER piuser

RUN curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.42.0/install.sh | bash
RUN bash -c '. $HOME/.nvm/nvm.sh && nvm install 24 && ln -sfn "$(dirname "$(dirname "$(nvm which default)")")" "$HOME/.nvm/current"'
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

WORKDIR /home/piuser
ENV PATH=/home/piuser/.local/bin:/home/piuser/.nvm/current/bin:$PATH
ENV LANG=C.UTF-8
ENV PI_OFFLINE=1
ENTRYPOINT [ "/bin/bash" ]
