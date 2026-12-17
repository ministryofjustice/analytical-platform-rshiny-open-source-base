# checkov:skip=CKV_DOCKER_2:Healthcheck instructions have not been added to container images
# checkov:skip=CKV_DOCKER_3:"Ensure that a user for the container has been created"

# hadolint global ignore=DL3008

FROM docker.io/rocker/r-ver:4.6.1@sha256:780bc87219250a6dfffef6c812999731986fd94d8d5f7e572d1157c923d1b4bb

ARG shinyserver=1.5.24.1035
ENV SHINY_SERVER_VERSION=${shinyserver}
ENV PANDOC_VERSION=3.10

# Retry flaky Ubuntu mirrors instead of failing the build on one timeout
RUN printf 'Acquire::Retries "5";\nAcquire::http::Timeout "30";\nAcquire::https::Timeout "30";\n' \
      > /etc/apt/apt.conf.d/80-retries

RUN /rocker_scripts/install_shiny_server.sh

ENV STRINGI_DISABLE_PKG_CONFIG=true \
  AWS_DEFAULT_REGION=eu-west-1 \
  TZ=Etc/UTC \
  LC_ALL=C.UTF-8

WORKDIR /srv/shiny-server

# Cleanup shiny-server dir
RUN rm -rf ./*

# Make sure the directory for individual app logs exists
RUN mkdir -p /var/log/shiny-server

# Ensure Python venv is installed (used by reticulate).
RUN apt-get update -y && \
  apt-get install -y --no-install-recommends \
  python3 \
  python3-pip \
  python3-venv \
  python3-dev \
  libxml2-dev \
  libssl-dev \
  libudunits2-dev \
  libgdal-dev \
  libgeos-dev \
  libproj-dev \
  linux-libc-dev \
  gdal-bin \
  git \
  libsqlite3-dev \
  python3-boto \
  xtail \
  libncursesw6=6.6+20260608-2 \
  libtinfo6=6.6+20260608-2 \
  ncurses-base=6.6+20260608-2 \
  ncurses-bin=6.6+20260608-2 \
  gzip=1.14-1ubuntu1 \
  libc6=2.44-1ubuntu3 \
  libc-bin=2.44-1ubuntu3 \
  libc-dev-bin=2.44-1ubuntu3 \
  libc6-dev=2.44-1ubuntu3 \
  locales=2.44-1ubuntu3 \
  apt=3.3.9 \
  libapt-pkg6.0t64=2.8.4ubuntu0.1 \
  libgssapi-krb5-2=1.22.1-3ubuntu2.1 \
  libk5crypto3=1.22.1-3ubuntu2.1 \
  libkrb5-3=1.22.1-3ubuntu2.1 \
  libkrb5support0=1.22.1-3ubuntu2.1 \
  libelf1t64=0.197-2 \
  libxi6=2:1.8.4-1 \
  binutils=2.47.50.20261204-2ubuntu1 \
  binutils-common=2.47.50.20261204-2ubuntu1 \
  binutils-x86-64-linux-gnu=2.47.50.20261204-2ubuntu1 \
  libbinutils=2.47.50.20261204-2ubuntu1 \
  libctf-nobfd0=2.47.50.20261204-2ubuntu1 \
  libctf0=2.47.50.20261204-2ubuntu1 \
  libgprofng0=2.47.50.20261204-2ubuntu1 \
  libsframe1=2.42-4ubuntu2.12 \
  libsasl2-2=2.1.28+dfsg1-11ubuntu2.1 \
  libsasl2-modules-db=2.1.28+dfsg1-11ubuntu2.1 \
  cpp-13=13.3.0-6ubuntu2~24.04.2 \
  cpp-13-x86-64-linux-gnu=13.3.0-6ubuntu2~24.04.2 \
  g++-13=13.3.0-6ubuntu2~24.04.2 \
  g++-13-x86-64-linux-gnu=13.3.0-6ubuntu2~24.04.2 \
  gcc-13=13.3.0-6ubuntu2~24.04.2 \
  gcc-13-base=13.3.0-6ubuntu2~24.04.2 \
  gcc-13-x86-64-linux-gnu=13.3.0-6ubuntu2~24.04.2 \
  gfortran-13=13.3.0-6ubuntu2~24.04.2 \
  gfortran-13-x86-64-linux-gnu=13.3.0-6ubuntu2~24.04.2 \
  libgcc-13-dev=13.3.0-6ubuntu2~24.04.2 \
  libgfortran-13-dev=13.3.0-6ubuntu2~24.04.2 \
  libstdc++-13-dev=13.3.0-6ubuntu2~24.04.2 \
  gcc-14-base=14.2.0-4ubuntu2~24.04.2 \
  libasan8=14.2.0-4ubuntu2~24.04.2 \
  libatomic1=14.2.0-4ubuntu2~24.04.2 \
  libcc1-0=14.2.0-4ubuntu2~24.04.2 \
  libgcc-s1=14.2.0-4ubuntu2~24.04.2 \
  libgfortran5=14.2.0-4ubuntu2~24.04.2 \
  libgomp1=14.2.0-4ubuntu2~24.04.2 \
  libhwasan0=14.2.0-4ubuntu2~24.04.2 \
  libitm1=14.2.0-4ubuntu2~24.04.2 \
  liblsan0=14.2.0-4ubuntu2~24.04.2 \
  libquadmath0=14.2.0-4ubuntu2~24.04.2 \
  libstdc++6=14.2.0-4ubuntu2~24.04.2 \
  libtsan2=14.2.0-4ubuntu2~24.04.2 \
  libubsan1=14.2.0-4ubuntu2~24.04.2



# APT Cleanup
RUN apt-get clean && rm -rf /var/lib/apt/lists/

COPY shiny-server.conf /etc/shiny-server/shiny-server.conf
COPY shiny-server.sh /usr/bin/shiny-server.sh
COPY gather_env_vars.py .

# Patch the shiny server to allow custom headers
RUN sed -i 's/createWebSocketClient(pathInfo)/createWebSocketClient(pathInfo, conn.headers)/' /opt/shiny-server/lib/proxy/sockjs.js
RUN sed -i "s/'referer'/'referer', 'cookie', 'user_email'/" /opt/shiny-server/node_modules/sockjs/lib/transport.js

# Bump vulnerable websocket-driver/serialize-javascript (removing nested copies), then remove bundled npm (cross-spawn/tar findings)
RUN NODE_DIR=/opt/shiny-server/ext/node \
  && PATH="${NODE_DIR}/bin:${PATH}" "${NODE_DIR}/bin/node" \
       "${NODE_DIR}/lib/node_modules/npm/bin/npm-cli.js" install \
       --prefix /opt/shiny-server \
       --no-save --no-audit --no-fund --ignore-scripts \
       websocket-driver@^0.8.3 serialize-javascript@^7.0.3 \
  && find /opt/shiny-server/node_modules/*/node_modules -maxdepth 1 -type d \
       \( -name websocket-driver -o -name serialize-javascript \) -exec rm -rf {} + \
  && rm -rf "${NODE_DIR}/lib/node_modules/npm" \
            "${NODE_DIR}/bin/npm" "${NODE_DIR}/bin/npx"

# Shiny runs as 'shiny' user, adjust app directory permissions
RUN userdel --force systemd-network
RUN groupmod -g 998 shiny
RUN usermod -u 998 -g 998 shiny
RUN chown -R 998:998 .
RUN chown -R 998:998 /etc/shiny-server
RUN chown -R 998:998 /var/lib/shiny-server

RUN chown -R 998:998 /opt/shiny-server
RUN chown -R 998:998 /var/log/shiny-server
RUN chown -R 998:998 /etc/init.d/shiny-server
RUN chown -R 998:998 /usr/local/lib/R/etc
RUN chown -R 998:998 /usr/local/lib/R/site-library
RUN chown 998:998 /usr/bin/shiny-server.sh
RUN chmod +x /usr/bin/shiny-server.sh

RUN chown 998:998 /etc/profile

EXPOSE 9999

CMD ["/usr/bin/shiny-server.sh"]
