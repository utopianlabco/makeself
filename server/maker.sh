sh build-installer.sh --source-prefix /usr/local/tupitube.desk --server-prefix /usr/local/tupitube.server --version 1.0.0
sudo sh dist/tupitube-server-1.0.0-linux-x64.run -- --prefix /usr/local/tupitube.server --with-tupitube /usr/local/tupitube.desk
