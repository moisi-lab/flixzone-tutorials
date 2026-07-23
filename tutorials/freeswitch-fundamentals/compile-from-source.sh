# Install build dependencies
apt-get update && apt-get install -y \
  build-essential cmake automake autoconf libtool pkg-config \
  libssl-dev zlib1g-dev libdb-dev libexpat1-dev libcurl4-openssl-dev \
  libpcre3-dev libspeex-dev libspeexdsp-dev libsqlite3-dev \
  libedit-dev libldns-dev libpq-dev libtiff-dev libjpeg-dev \
  libavformat-dev libswscale-dev liblua5.3-dev \
  libopus-dev libsndfile1-dev uuid-dev \
  python3-dev erlang-dev yasm nasm \
  git wget unzip

# Clone the repository
cd /usr/local/src
git clone https://github.com/signalwire/freeswitch.git -b v1.10 freeswitch
cd freeswitch

# Install libks and signalwire-c dependencies
git clone https://github.com/signalwire/libks.git
cd libks && cmake . -DCMAKE_INSTALL_PREFIX=/usr && make install && cd ..

git clone https://github.com/signalwire/signalwire-c.git
cd signalwire-c && cmake . -DCMAKE_INSTALL_PREFIX=/usr && make install && cd ..

# Bootstrap and configure
cd /usr/local/src/freeswitch
./bootstrap.sh -j

# Edit modules.conf to enable/disable modules before building
# nano modules.conf

./configure --prefix=/usr/local/freeswitch

# Build and install
make -j$(nproc)
make install

# Install sounds and music on hold
make cd-sounds-install cd-moh-install

# Create system user
useradd -r -s /bin/false freeswitch
chown -R freeswitch:freeswitch /usr/local/freeswitch
