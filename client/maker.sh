cd /home/xtingray/tupitube/makeself/client
./build-installer.sh \
  --source-prefix /usr/local/tupitube.desk \
  --version 0.2.24 \
  --with-qt /home/xtingray/Qt5/5.15.2/gcc_64/lib \
  --with-ffmpeg /usr/local/ffmpeg/lib \
  --with-quazip /usr/local/quazip/lib \
  --with-libsndfile /usr/local/libsndfile/lib

sudo sh dist/tupitube-desk-0.2.24-linux-x64.run -- --prefix /usr/local/tupitube.desk
