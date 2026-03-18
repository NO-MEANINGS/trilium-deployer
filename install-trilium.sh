#! /bin/sh

set -e

repo="TriliumNext/Trilium"
api_url="https://api.github.com/repos/$repo/releases/latest"
# if you modified install and data path here,
# you have to modify the rc script accordingly.
install_path="/opt/trilium/bin"
data_path="/opt/trilium/data"

# check root
if ! [ $(id -u) = 0 ]; then
   echo "I am not root!"
   exit 1
fi

# check dependency
for cmd in curl jq; do
     if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: $cmd not found" >&2
        exit 1
    fi
done

echo "Downloading from ${download_url}"
download_url=$(curl -s "$api_url" | jq -r '
    first(.assets[] |
        select(.name | ascii_downcase | contains("server") and contains("x64")) |
        .browser_download_url
    )
')
curl -L -o /tmp/trilium.tmp "$download_url"
mv /tmp/trilium.tmp /tmp/trilium

echo "Extracting trilium to ${install_path}"
tar -xJ -C /tmp -f /tmp/trilium
mkdir -p "$install_path"
cp -R /tmp/TriliumNotes-Server-*-linux-x64/* "${install_path}"

echo "Cleaning up"
rm -f /tmp/trilium
rm -fr /tmp/TriliumNotes-Server-*-linux-x64

echo "Installing rc script to /usr/local/etc/rc.d/trilium"
cat > /usr/local/etc/rc.d/trilium << 'EOF'
#!/bin/sh

# PROVIDE: trilium
# REQUIRE: DAEMON
# KEYWORD: shutdown
#
# Add the following lines to /etc/rc.conf.local or /etc/rc.conf
# to enable this service:
#
# trilium_enable (bool):        Set to NO by default.
#                               Set it to YES to enable trilium.
# trilium_install (path):       Directroy where trilium is installed.
#
# trilium_data (path):          Directory where trilium data is stored.
#
# trilium_user (user):          Set user to run trilium.
#                               Default is "trilium".
# trilium_group (group):        Set group to run trilium
#                               Default is "trilium".

. /etc/rc.subr

name="trilium"
rcvar="trilium_enable"

load_rc_config $name

: ${trilium_enable:="NO"}
: ${trilium_install=/opt/trilium/bin}
: ${trilium_data=/opt/trilium/data}
: ${trilium_user:="trilium"}
: ${trilium_group=${trilium_group:-$trilium_user}}

pidfile=/var/run/trilium.pid
procname="${trilium_install}/node/bin/node"
trilium_env="TRILIUM_DATA_DIR=${trilium_data}"
command=/usr/sbin/daemon
command_args="-cf -p ${pidfile} ${procname} ${trilium_install}/main.cjs"

start_precmd=trilium_startprecmd

trilium_startprecmd()
{
        if [ ! -e ${pidfile} ]; then
                install -o ${trilium_user} -g ${trilium_group} /dev/null ${pidfile};
        fi
}

run_rc_command "$1"
EOF
chmod +x /usr/local/etc/rc.d/trilium

echo "Creating user trilium if not exist"
if ! pw usershow trilium >/dev/null 2>&1; then
    pw useradd trilium -d /nonexistent -s /usr/sbin/nologin -c "Trilium Next Daemon"
fi

echo "Creating trilium's data directory"
mkdir -p "${data_path}"
chown -R trilium:trilum "${data_path}"

echo "All done."
echo "------------------------"
echo "To enable trilium service, run 'sysrc trilium_enable=YES'"
echo "------------------------"
echo "You might need to open the port on your firewall for trilium."
echo "------------------------"
echo "You need linuxulator and a linux userland to make your trilim run."
echo "sysrc linux_enable=YES"
