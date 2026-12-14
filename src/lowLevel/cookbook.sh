#!/bin/bash
# see README.md for script description

function pkg_essential {
    local PACKAGES="apt-transport-https apt-listbugs aptitude wget net-tools bash-completion p7zip-full build-essential gdebi rsync ntpsec"
    local DIRMNGR="dirmngr" # there might be glitches with gpg without dirmngr -> ensure it's presence

    aptGetInstall $PACKAGES $DIRMNGR

    sudo -u $SCRIPT_EXECUTING_USER mkdir ~/.config -p
}

function pkg_fonts {
    #local PACKAGES="fontconfig-infinality fonts-noto-color-emoji"
    local PACKAGES="fonts-noto-color-emoji"
    local MAX_UBUNTU_VERSION="xenial" # repository doesn't support newer Ubuntu versions atm
    #local REPO_ROW="deb http://ppa.launchpad.net/no1wantdthisname/ppa/ubuntu $MAX_UBUNTU_VERSION main"
    #local REPO_KEY_URL=`gpgKeyUrlFromKeyring keyserver.ubuntu.com E985B27B` # key can be found at https://launchpad.net/~no1wantdthisname/+archive/ubuntu/ppa

    #addAptRepository infinalityFonts "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES

    # in some situation you might need to run manually
    # sudo bash /etc/fonts/infinality/infctl.sh setstyle
    # and select 3) linux from the menu
}

function pkg_networkManager {
    local PACKAGES="network-manager bridge-utils"

    # see https://wiki.debian.org/NetworkManager#Wired_Networks_are_Unmanaged
    applyPatch /etc/NetworkManager/NetworkManager.conf < $SANAGER_DATA_SOURCE_DIR/misc/NetworkManager.conf.diff || PATCH_PROBLEM=$?

    if [[ "$PATCH_PROBLEM" == "0" ]]; then
        systemctl restart NetworkManager
    fi

    aptGetInstall $PACKAGES
}

function pkg_networkManagerGui {
    local PACKAGES="network-manager-applet nm-connection-editor"

    aptGetInstall $PACKAGES
}

function pkg_desktopDisplayEtc {
    local PACKAGES="dconf-cli"
    local XORG="xorg"
    local DESKTOP="mate mate-desktop-environment mate-desktop-environment-extras mate-tweak"
    local DISPLAY="lightdm"

    aptGetInstall $XORG # run this first separately to prevent D-bus init problems
    aptGetInstall $PACKAGES $DESKTOP $DISPLAY
}

function pkg_audio {
    local PACKAGES="pulseaudio easyeffects lsp-plugins"

    aptGetInstall $PACKAGES
}

function pkg_amdCpuDrivers {
    local PACKAGES="firmware-linux-nonfree"
    #firmware-linux-nonfree is proprietary microcode - needed in current version of debian for free driver to work

    aptGetInstall $PACKAGES
}

function pkg_amdGpuDrivers {
    local PACKAGES="mesa-va-drivers"

    aptGetInstall $PACKAGES
}

# TODO: improve cookbook's recipes naming or way how to invoke them
#       `dropbox` here conflicts with `dropbox` command that is installed
#       that makes ``dropbox start -i` call recursively calling this (install) function`
# TODO: make dropbox work - it unpredictably throws http error 404 when downloading install package and that breaks tests
#       NOTE: possibly not an issue anymore since `dropbox` from external repository has been replaced by `caja-dropbox`
function pkg_dropboxPackage {
    local PACKAGES="caja-dropbox"

    aptGetInstall $PACKAGES

    dropbox start -i
}


function pkg_userEssential {
    local PACKAGES="curl vim htop iotop-c"

    aptGetInstall $PACKAGES
}

function pkg_webBrowsers {
    local PACKAGES="chromium"
    local PACKAGE_FIREFOX=$(is_debian_sid && echo "firefox" || echo "firefox-esr")

    aptGetInstall $PACKAGES $PACKAGE_FIREFOX

    pkg_librewolf
}

function pkg_diskUtils {
    local PACKAGES="smartmontools"

    aptGetInstall $PACKAGES
}

function pkg_diskUtilsGui {
    local PACKAGES="gnome-disk-utility gparted"

    aptGetInstall $PACKAGES
}

function pkg_terminalImprovements {
    local PACKAGES="fzf duf tailspin"

    aptGetInstall $PACKAGES
}

function pkg_2dPrint {
    local PACKAGES="cups cups-browsed xsane simple-scan gscan2pdf"

    aptGetInstall $PACKAGES
    systemctl restart cups-browsed
}

function pkg_sublimeText {
    local DEB_FILE="sublime-text_build-4200_amd64.deb"
    local PACKAGE_URL="https://download.sublimetext.com/$DEB_FILE"
    local PACKAGE_CONTROL_DOWNLOAD_URL="https://github.com/wbond/package_control/releases/download/4.0.8/Package.Control.sublime-package"
    local CONFIG_DIR=~/.config/sublime-text

    function refreshConfiguration {
        local INSTALLED_PACKAGES_DIR="$CONFIG_DIR/Installed Packages"
        local PACKAGE_LOCAL_NAME="Ondratra"
        local FILES_TO_SYMLINK=("Preferences.sublime-settings.symlinktarget" "Default (Linux).sublime-keymap.symlinktarget" "SideBarEnhancements" "Package Control.sublime-settings.symlinktarget" "Package Control.user-ca-bundle.symlinktarget")

        # download editor's configuration and setup everything
        sudo -u $SCRIPT_EXECUTING_USER mkdir $CONFIG_DIR -p
        mkdir "$INSTALLED_PACKAGES_DIR" -p
        mkdir "$CONFIG_DIR/Packages/User" -p
        cp "$SANAGER_DATA_SOURCE_DIR/sublimeText" "$CONFIG_DIR/Packages/$PACKAGE_LOCAL_NAME" -rT

        # NOTE: my own theme depends on Soda theme being installed - use it if it's available.
        #       Otherwise keep theme commented out to prevent SublimeText from crashing on start
        if [ -f "$INSTALLED_PACKAGES_DIR/Theme - Soda.sublime-package" ]; then
            sed -i 's|^\( *\)//\("theme":\)|\1\2|' "$CONFIG_DIR/Packages/$PACKAGE_LOCAL_NAME/Preferences.sublime-settings.symlinktarget"
        fi

        # NOTE: symlinking package control settings wreak havoc to sublime -> resulted in removing all packages
        #       and then installing ALL packages available to package control; that's why all symlinked files have
        #       suffix `.symlinktarget` so they are ignored by Sublime Text on their own
        for TMP_FILE in "${FILES_TO_SYMLINK[@]}"; do
            local TARGET_FILE_NAME="${TMP_FILE/.symlinktarget/}"
            ln -sfn "../$PACKAGE_LOCAL_NAME/$TMP_FILE" "$CONFIG_DIR/Packages/User/$TARGET_FILE_NAME"
        done

        # download package control when absent
        if [ ! -f "$INSTALLED_PACKAGES_DIR/Package Control.sublime-package" ]; then
            # download package control for sublime text -> it will download all other packages on first run
            wgetDownload $PACKAGE_CONTROL_DOWNLOAD_URL -O "$INSTALLED_PACKAGES_DIR/Package Control.sublime-package"
        fi

        # pass folder permission to relevant user
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_DIR
    }

    dpkgDownloadAndInstall sublimeText "$DEB_FILE" "$PACKAGE_URL"
    refreshConfiguration
}

# newest version of nodejs (not among Debian packages yet)
function pkg_nodejs {
    local PACKAGES="nodejs"

    # uncomment and update when some version of node than available in Debian repositoriesis needed
    # ---
    #local REPO_ROW="deb https://deb.nodesource.com/node_18.x $NOWADAYS_DEBIAN_VERSION main"
    #local REPO_KEY_URL="https://deb.nodesource.com/gpgkey/nodesource.gpg.key"

    #addAptRepository nodejs "$REPO_ROW" $REPO_KEY_URL
    # ---

    aptGetInstall $PACKAGES
}

function pkg_npm {
    local PACKAGES="npm"

    aptGetInstall $PACKAGES

    npm install -g pnpm
}

function pkg_rust {
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sudo -u $SCRIPT_EXECUTING_USER sh -s -- -y
}

function pkg_solidity_foundry {
    local BIN_URL="https://raw.githubusercontent.com/foundry-rs/foundry/HEAD/foundryup/foundryup"
    local INSTALL_DIR="/opt/foundryup"
    local INSTALL_FILE="$INSTALL_DIR/foundryup"

    if [ -f "$INSTALL_FILE" ]; then
        return
    fi

    mkdir -p "$INSTALL_DIR"
    mkdir -p ~/.foundry/bin
    mkdir -p ~/.foundry/share/man/man1
    chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" ~/.foundry

    wgetDownload --directory-prefix "$INSTALL_DIR" "$BIN_URL"
    chmod +x "$INSTALL_FILE"

    echo "export PATH=\$PATH:$INSTALL_DIR" >> ~/.bashrc
    echo "export PATH=\$PATH:~/.foundry/bin" >> ~/.bashrc
}

function pkg_yarn {
    local PACKAGES="yarnpkg"

    aptGetInstall $PACKAGES

    addAlias yarn yarnpkg

    function disableTelemetry {
        return
        if [[ `yarnpkg config get enableTelemetry` == "false" ]]; then
            return
        fi

        # TODO: check the status and prevent this setup of unnecessary tmp repository if telemetry is already disabled

        # NOTE: setup of dummy yarn repository is needed to disable telemetry
        #       see https://github.com/yarnpkg/yarn/issues/8882#issuecomment-1443786491 for more info
        local YARN_TEMP_DIR="$SANAGER_INSTALL_TEMP_DIR/myTestRepo"
        mkdir -p $YARN_TEMP_DIR
        cd $YARN_TEMP_DIR
        yarnpkg init -y
        yarnpkg set version berry

        # now telemetry can be finally disabled (other settings can be possibly set up here)
        yarnpkg config set --home enableTelemetry false

        rm -r $YARN_TEMP_DIR
    }

    disableTelemetry
}

# Linux Apache MySQL PHP
function pkg_lamp {
    # subversion(svn) is needed by some composer(https://getcomposer.org/) packages, etc.
    # it must be installed even when not directly used by system users
    local PACKAGES="mariadb-server apache2 php libapache2-mod-php subversion"
    local PHP_EXTENSIONS="php-curl php-gd php-mysql php-pdo-pgsql php-json php-soap php-apcu php-xml php-mbstring php-yaml"

    function wordpressCli {
        if ! which wp-cli > /dev/null; then
            local PHAR_URL="https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar"
            wgetDownload --directory-prefix $SANAGER_INSTALL_DIR $PHAR_URL

            chmod +x $SANAGER_INSTALL_DIR/wp-cli.phar
            mv $SANAGER_INSTALL_DIR/wp-cli.phar /usr/local/bin/wp-cli
        fi
    }

    local MYSQL_NEEDS_RESET="1"
    if isInstalled "mariadb-server"; then
        local MYSQL_NEEDS_RESET="0"
    fi

    aptGetInstall $PACKAGES $PHP_EXTENSIONS
    a2enmod rewrite && a2enmod vhost_alias
    wordpressCli
    usermod -a -G www-data $SCRIPT_EXECUTING_USER

    if [[ $MYSQL_NEEDS_RESET == "1" ]]; then
        effect_changeMysqlPassword ""
    fi
}

function pkg_mongodb {
    local PACKAGES="mongodb-org"
    local REPO_ROW="deb https://repo.mongodb.org/apt/debian bookworm/mongodb-org/8.0 main"
    local REPO_KEY_URL="https://www.mongodb.org/static/pgp/server-8.0.asc"

    addAptRepository mongodb "$REPO_ROW" $REPO_KEY_URL

    aptGetInstall $PACKAGES

    function installMongoDbCompass {
        local OPT_DIR="$SANAGER_INSTALL_DIR/mongodb"
        local VERSION="1.45.4"
        local DEB_FILE="mongodb-compass_${VERSION}_amd64.deb"
        local DEB_FILE_URL="https://downloads.mongodb.com/compass/${DEB_FILE}"

        if [ -f "$OPT_DIR/$DEB_FILE" ]; then
            return
        fi

        mkdir $OPT_DIR -p
        cd $OPT_DIR
        wgetDownload $DEB_FILE_URL -O "$OPT_DIR/$DEB_FILE"
        dpkgInstall $DEB_FILE
    }

    installMongoDbCompass
}

function pkg_heroku {
    local PACKAGES="heroku"
    local REPO_ROW="deb https://cli-assets.heroku.com/apt ./"
    local REPO_KEY_URL="https://cli-assets.heroku.com/apt/release.key"

    addAptRepository heroku "$REPO_ROW" $REPO_KEY_URL

    aptInstall $PACKAGES
}

function pkg_firebase {
    npm install -g firebase-tools
}

function pkg_docker {
    local PACKAGES="docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin"
    local REPO_ROW="deb https://download.docker.com/linux/debian $NOWADAYS_DEBIAN_VERSION stable"
    local REPO_KEY_URL="https://download.docker.com/linux/debian/gpg"

    addAptRepository docker "$REPO_ROW" $REPO_KEY_URL

    aptInstall $PACKAGES

    addUserToGroup "$SCRIPT_EXECUTING_USER" docker

    function installLazydocker {
        local VERSION="0.24.1"
        local RELEASE_FILE="lazydocker_${VERSION}_Linux_x86_64.tar.gz"
        local RELEASE_URL="https://github.com/jesseduffield/lazydocker/releases/download/v${VERSION}/${RELEASE_FILE}"
        local OPT_DIR="$SANAGER_INSTALL_DIR/lazydocker"

        if [ -f "$OPT_DIR/$RELEASE_FILE" ]; then
            return
        fi

        mkdir $OPT_DIR -p
        cd $OPT_DIR
        wgetDownload $RELEASE_URL -O "$OPT_DIR/$RELEASE_FILE"
        tar -xzf $RELEASE_FILE

        echo "export PATH=\$PATH:$OPT_DIR" >> ~/.bashrc
    }

    installLazydocker
}

function pkg_pdftools {
    local PACKAGES="pdfarranger img2pdf"

    aptGetInstall $PACKAGES
}

function pkg_pandoc {
    local PACKAGES="pandoc"

    aptGetInstall $PACKAGES
}

function pkg_openvpn {
    local PACKAGES="openvpn network-manager-openvpn network-manager-openvpn-gnome network-manager-pptp  network-manager-pptp-gnome"

    aptGetInstall $PACKAGES
}

function pkg_wireguard {
    local PACKAGES="wireguard"

    aptGetInstall $PACKAGES
}

# screen capture
function pkg_obsStudio {
    local PACKAGES="obs-studio"

    aptGetInstall $PACKAGES
}

function pkg_rabbitVCS {
    local PACKAGES="rabbitvcs-core python3-caja"
    local EXTENSION_DIR=~/.local/share/caja-python/extensions/
    local FILENAME="RabbitVCS.py"

    aptGetInstall $PACKAGES

    # copy python extension to th right place
    if [ ! -f $EXTENSION_DIR ]; then
        mkdir $EXTENSION_DIR -p
    fi
    cp "$SANAGER_DATA_SOURCE_DIR/caja/$FILENAME.template" "$EXTENSION_DIR/$FILENAME"
}

function pkg_unity3d {
    #local DEB_FILE="unity-editor_amd64-5.6.1xf1Linux.deb"
    #local DOWNLOAD_HASH="6a86e542cf5c"

    #local DEB_FILE="unity-editor_amd64-2017.1.1xf1Linux.deb"
    #local DOWNLOAD_HASH="f4fc8fd4067d"

    local DEB_FILE="unity-editor_amd64-5.5.1xf1Linux.deb"
    local DOWNLOAD_HASH="f5287bef00ff"


    local OPT_DIR="$SANAGER_INSTALL_DIR/unity3d"

    # TODO: this is not finished
    function androidSdk {
        local PACKAGES="libc6:i386 libncurses5:i386 libstdc++6:i386 lib32z1 libbz2-1.0:i386"
        local JAVA="default-jdk"
        local SDK_ZIP_FILE="android-studio-ide-162.4069837-linux.zip"
        local URL="https://dl.google.com/dl/android/studio/ide-zips/2.3.3.0/$SDK_ZIP_FILE"

        #http://dl-ssl.google.com/android/repository/tools_r25.2.5-linux.zip
        #https://docs.unity3d.com/Manual/AttachingMonoDevelopDebuggerToAnAndroidDevice.html

        if [ ! -f "$OPT_DIR/$SDK_ZIP_FILE" ]; then
            wgetDownload $URL -O "$OPT_DIR/$SDK_ZIP_FILE"
        fi

        aptInstall $PACKAGES $JAVA
    }

    mkdir $OPT_DIR -p
    cd $OPT_DIR
    if [ ! -f "$OPT_DIR/$DEB_FILE" ]; then
        wgetDownload "http://beta.unity3d.com/download/$DOWNLOAD_HASH/$DEB_FILE" -O "$OPT_DIR/$DEB_FILE"
    fi
    aptInstall "$OPT_DIR/$DEB_FILE"

    androidSdk
}

function pkg_godotEngine {
    local APP_FILENAME="Godot_v2.1.4-stable_x11.64"
    local ZIP_FILENAME="$APP_FILENAME.zip"
    local OPT_DIR="$SANAGER_INSTALL_DIR/godot"
    local OPT_TEMP_DIR="$SANAGER_INSTALL_TEMP_DIR/godot"
    local VERSION="2.1.4"
    local RESULT_APP_NAME="godotEngine_$VERSION"

    local APP_PATH="$OPT_DIR/$APP_FILENAME"
    local ZIP_PATH="$OPT_TEMP_DIR/$ZIP_FILENAME"

    mkdir $OPT_DIR -p
    mkdir $OPT_TEMP_DIR -p

    if [ ! -f "$ZIP_PATH" ]; then
        wgetDownload "https://downloads.tuxfamily.org/godotengine/$VERSION/$ZIP_FILENAME" -O "$ZIP_PATH"
    fi

    if [ ! -f "$APP_PATH" ]; then
        local DESKTOP_DIR=$(xdg-user-dir DESKTOP)
        7z x "$ZIP_PATH" -o"$OPT_DIR"
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $OPT_DIR
        ln -s "$APP_PATH" "$DESKTOP_DIR/$RESULT_APP_NAME"
    fi
}

# requires manual wizard walk-through
function pkg_androidStudio {
    local PACKAGES="lib32stdc++6"
    local APP_FILENAME="android-studio-ide-181.5056338-linux"
    local ZIP_FILENAME="$APP_FILENAME.zip"
    local OPT_DIR="$SANAGER_INSTALL_DIR/androidStudio"
    local OPT_TEMP_DIR="$SANAGER_INSTALL_TEMP_DIR/androidStudio"
    local VERSION="3.2.1.0"

    local APP_PATH="$OPT_DIR/android-studio"
    local ZIP_PATH="$OPT_TEMP_DIR/$ZIP_FILENAME"

    mkdir $OPT_DIR -p
    mkdir $OPT_TEMP_DIR -p

    aptInstall $PACKAGES

    if [ ! -f "$ZIP_PATH" ]; then
        wgetDownload "https://dl.google.com/dl/android/studio/ide-zips/$VERSION/$ZIP_FILENAME" -O "$ZIP_PATH"
    fi

    if [ ! -d "$APP_PATH" ]; then
        7z x "$ZIP_PATH" -o"$OPT_DIR"
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $OPT_DIR
    fi

    # run this manually
    # "$APP_PATH/bin/studio.sh"
}

function pkg_datovka {
    local PACKAGES="datovka"
    local REPO_ROW="deb http://ppa.launchpad.net/cz.nic-labs/datovka/ubuntu $NOWADAYS_UBUNTU_VERSION main"
    local REPO_KEY_URL=`gpgKeyUrlFromKeyring keyserver.ubuntu.com F9C59A45` # key can be found at https://launchpad.net/~cz.nic-labs/+archive/ubuntu/datovka

    addAptRepository datovka "$REPO_ROW" $REPO_KEY_URL

    aptGetInstall $PACKAGES
}

function pkg_versioningAndTools {
    local PACKAGES="git subversion"

    aptGetInstall $PACKAGES
}

function pkg_versioningAndToolsGui {
    local PACKAGES="meld"

    aptGetInstall $PACKAGES
}

function pkg_officePack {
    local PACKAGES="libreoffice libreoffice-gtk3 thunderbird"

    aptGetInstall $PACKAGES
}

function pkg_virtualbox {
    local PACKAGES="virtualbox"

    aptGetInstall $PACKAGES
}

function pkg_sanagerTestsPrerequisities {
    function useSystemVirt {
        # TODO: prevent duplicates + abstract adding of directives into bashrc
        echo "export LIBVIRT_DEFAULT_URI=qemu:///system" >> ~/.bashrc

        source ~/.bashrc
    }

    function prepareNvidiaSupport {
        function prepareNvidiaSupport_appArmor {
            install -Dm644 "$SANAGER_DATA_SOURCE_DIR/libvirt/apparmor/libvirt-qemu" /etc/apparmor.d/local/abstractions/libvirt-qemu
        }

        function prepareNvidiaSupport_qemu {
            local CONFIG_FILE="/etc/libvirt/qemu.conf"

            # uncomment block if still commented
            sed -i '/^#cgroup_device_acl = \[/,/^#\]/ s/^#//' "$CONFIG_FILE"

            # insert new entries after the opening line when absent
            grep -qF '"/dev/nvidia0",' "$CONFIG_FILE" ||
            sed -i '/^cgroup_device_acl = \[/r /dev/stdin' "$CONFIG_FILE" <<'EOF'
                "/dev/nvidia0",
                "/dev/nvidiactl",
                "/dev/nvidia-modeset",
                "/dev/nvidia-uvm",
                "/dev/nvidia-uvm-tools",

EOF
        }

        prepareNvidiaSupport_appArmor
        prepareNvidiaSupport_qemu

        systemctl restart libvirtd
        systemctl reload apparmor
    }

    # see `tests/scripts/vmInstallTests.sh` for up to date list
    local TESTS_DEPENDENCIES=`listTestingDependencies`

    aptGetInstall $TESTS_DEPENDENCIES

    usermod -a -G libvirt,kvm $SCRIPT_EXECUTING_USER

    useSystemVirt
    ensureVMNetworksExist "IsolatedNetwork"

    prepareNvidiaSupport
}

function pkg_remoteControlGui {
    local PACKAGES="virt-manager remmina remmina-plugin-spice"

    aptGetInstall $PACKAGES
}

function pkg_steam {
    local PACKAGES="steam"

    local TMP=`dpkg --print-foreign-architectures`
    if [[ "$TMP" != "i386" ]]; then
        dpkg --add-architecture i386
        aptUpdate
    fi

    # pre-accept license
    echo steam steam/question select "I AGREE" | sudo debconf-set-selections
    echo steam steam/license note '' | sudo debconf-set-selections

    aptGetInstall $PACKAGES

    # remove license pre-acceptance
    echo UNREGISTER steam/question | sudo debconf-communicate steam > /dev/null
    echo UNREGISTER steam/license | sudo debconf-communicate steam > /dev/null
}

function pkg_rhythmbox {
    # package rhythmbox-plugins is needed now because llyrics plugin itself doesn't install all dependencies needed for it to work
    local PACKAGES="rhythmbox rhythmbox-plugins libflac14 flac"

    # plugins for lyrics are disabled for now - launchpad has old signature (rsa1024)
    #local PACKAGES="rhythmbox rhythmbox-plugins rhythmbox-plugin-llyrics libflac14 flac"
    #local REPO_ROW="deb http://ppa.launchpad.net/fossfreedom/rhythmbox-plugins/ubuntu $NOWADAYS_UBUNTU_VERSION main"
    #local REPO_KEY_URL=`gpgKeyUrlFromKeyring keyserver.ubuntu.com 143BC139DC5B097AA27C821B07089EBCF3AC1FCD` # key can be found at https://launchpad.net/~fossfreedom/+archive/ubuntu/rhythmbox-plugins

    #addAptRepository rhytmbox-plugins "$REPO_ROW" $REPO_KEY_URL

    aptGetInstall $PACKAGES
}

function pkg_lutris {
    local PACKAGES="lutris dxvk"
    local RECOMMANDED_PACKAGES="libgnutls30:i386 libldap2:i386 libgpg-error0:i386 libxml2:i386 libasound2-plugins:i386 libsdl2-2.0-0:i386 libfreetype6:i386 libdbus-1-3:i386 libsqlite3-0:i386"
    local REPO_ROW="deb http://download.opensuse.org/repositories/home:/strycore/Debian_Unstable/ ./"
    local REPO_KEY_URL="https://download.opensuse.org/repositories/home:/strycore/Debian_Unstable/Release.key"

    addAptRepository lutris "$REPO_ROW" $REPO_KEY_URL

    aptGetInstall $PACKAGES $RECOMMANDED_PACKAGES
}

function pkg_multimedia {
    local PACKAGES="ffmpeg"

    aptGetInstall $PACKAGES
}

function pkg_multimediaGui {
    local PACKAGES="vlc transmission easytag ardour mpv gimp yt-dlp"

    aptGetInstall $PACKAGES
}

function pkg_multimedia_necessary {
    local PACKAGES="imagemagick"

    aptGetInstall $PACKAGES
}

function pkg_newestLinuxKernel {
    local KERNEL_VERSION=$(is_debian_sid && echo "7.1.13+deb14" || echo "6.12.107+deb13")
    local PACKAGES="linux-image-$KERNEL_VERSION-amd64 linux-headers-$KERNEL_VERSION-amd64"

    aptGetInstall $PACKAGES
}

function pkg_hardwareAnalysis {
    local PACKAGES="hardinfo"

    aptGetInstall $PACKAGES
}

function pkg_redshift {
    local PACKAGES="redshift-gtk"
    local CONFIG_FILE_PATH=~/.config/redshift.conf

    if [ ! -f $CONFIG_FILE_PATH ]; then
        cp $SANAGER_DATA_SOURCE_DIR/misc/redshift.conf $CONFIG_FILE_PATH
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_FILE_PATH
    fi

    aptGetInstall $PACKAGES

    autostartApplication "redshift-gtk.desktop"
}

function pkg_brave {
    local PACKAGES="brave-browser"
    local REPO_ROW="deb https://brave-browser-apt-release.s3.brave.com/ stable main"
    local REPO_KEY_URL="https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg"

    addAptRepository brave "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES
}

function pkg_networkFileShareServer {
    function setupZfsNfs {
        PACKAGES="nfs-kernel-server"

        aptGetInstall $PACKAGES

        cp -f "$SANAGER_DATA_SOURCE_DIR/nfs/__sanagerConfig.conf" /etc/nfs.conf.d/

        systemctl restart nfs-server
    }

    setupZfsNfs
}

function pkg_networkFileShareClient {
    PACKAGES="nfs-common"

    aptGetInstall $PACKAGES
}

function pkg_firewall {
    function setupInitialRules {
        ufw default deny incoming
        ufw default allow outgoing

        # ssh - very permisive to cover all possible networks -> restrict it manually later on
        ufw allow ssh

        ufw enable
    }

    PACKAGES="ufw"

    local NEEDS_INIT=$(isInstalled ufw && echo "false" || echo "true")

    aptGetInstall $PACKAGES

    if [[ "$NEEDS_INIT" == "true" ]]; then
        setupInitialRules
    fi
}

# keybase not supported for now due to obsolete repo signature (SHA1)
#function keybase {
#    PACKAGES="keybase"
#    REPO_ROW="deb http://prerelease.keybase.io/deb stable main"
#    REPO_KEY_URL="https://keybase.io/docs/server_security/code_signing_key.asc"
#
#    addAptRepository keybase "$REPO_ROW" $REPO_KEY_URL
#    aptGetInstall $PACKAGES
#
#    # this file sometimes gets autogenerated but conflits Sanager's Keybase source
#    rm -f /etc/apt/sources.list.d/keybase.list
#}

# slack not supported for now due to obsolete repo signature (SHA1)
function pkg_slack {
    local LATEST_VERSION="4.49.89"
    local DEB_FILE="slack-desktop-${LATEST_VERSION}-amd64.deb"
    local PACKAGE_URL="https://downloads.slack-edge.com/desktop-releases/linux/x64/$LATEST_VERSION/$DEB_FILE"

    dpkgDownloadAndInstall slack "$DEB_FILE" "$PACKAGE_URL"
}

function pkg_signal {
    local PACKAGES="signal-desktop"
    local REPO_ROW="deb https://updates.signal.org/desktop/apt xenial main"
    local REPO_KEY_URL="https://updates.signal.org/desktop/apt/keys.asc" # TODO - save and check key's checksum

    addAptRepository signal "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES
}

function pkg_zoom {
    local PACKAGES_DEPENDENCIES=""
    local DEB_FILE="zoom_amd64.deb"
    local PACKAGE_URL="https://zoom.us/client/latest/$DEB_FILE"

    aptGetInstall $PACKAGES_DEPENDENCIES
    dpkgDownloadAndInstall zoom "$DEB_FILE" "$PACKAGE_URL"
}

function pkg_obsidian {
    local LATEST_VERSION="1.8.9"
    local DEB_FILE=obsidian_${LATEST_VERSION}_amd64.deb
    local PACKAGE_URL="https://github.com/obsidianmd/obsidian-releases/releases/download/v${LATEST_VERSION}/$DEB_FILE"

    dpkgDownloadAndInstall obsidian "$DEB_FILE" "$PACKAGE_URL"
}

function pkg_hardwareSensors {
    local PACKAGES="lm-sensors"

    aptGetInstall $PACKAGES
}

function pkg_corectrl {
    local PACKAGES="corectrl"

    aptGetInstall $PACKAGES

    autostartApplication "org.corectrl.CoreCtrl.desktop"

    local GROUP=`id -gn $SCRIPT_EXECUTING_USER`
    sed -e "s|__\$GROUP__|$GROUP|g" $SANAGER_DATA_SOURCE_DIR/misc/90-corectrl.rules > /etc/polkit-1/rules.d/90-corectrl.rules
}

function pkg_coolercontrol {
    local PACKAGES="coolercontrol"
    local REPO_ROW="deb https://dl.cloudsmith.io/public/coolercontrol/coolercontrol/deb/debian $NOWADAYS_DEBIAN_VERSION main"
    local REPO_KEY_URL="https://dl.cloudsmith.io/public/coolercontrol/coolercontrol/gpg.668189E5007F5A8D.key"
    local CONFIG_DIR=~/.config/coolercontrol

    function refreshConfiguration {
        # setup configuration
        cp "$SANAGER_DATA_SOURCE_DIR/coolercontrol" "$CONFIG_DIR" -rT

        # pass folder permission to relevant user
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_DIR
    }

    addAptRepository coolercontrol "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES
    refreshConfiguration

    systemctl enable coolercontrold.service
    systemctl start coolercontrold.service
}

function pkg_discord {
    local DEB_FILE=discord.deb
    local PACKAGE_URL="https://discord.com/api/download?platform=linux&format=deb"

    dpkgDownloadAndInstall discord "$DEB_FILE" "$PACKAGE_URL"
}

function pkg_dotnet {
    #local PACKAGES="dotnet-sdk-6.0 dotnet-sdk-7.0" # installing dotnet-sdk-7.0 is problematic when developing dotnet 6.0 app
    local PACKAGES="dotnet-sdk-6.0"
    local REPO_ROW="deb https://packages.microsoft.com/debian/11/prod $NOWADAYS_DEBIAN_VERSION main"
    local REPO_KEY_URL="https://packages.microsoft.com/keys/microsoft.asc"

    # disable telemetry - needs to happen before package install
    addGlobalEnvVariable dotnet "DOTNET_CLI_TELEMETRY_OPTOUT=true"

    addAptRepository dotnet "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES

    dotnet tool install --global dotnet-ef
}

function pkg_vscodium {
    local PACKAGES="codium codium-insiders"
    local REPO_ROW="deb https://paulcarroty.gitlab.io/vscodium-deb-rpm-repo/debs vscodium main"
    local REPO_KEY_URL="https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg"

    addAptRepository vscodium "$REPO_ROW" $REPO_KEY_URL
    aptGetInstall $PACKAGES
}

function pkg_nix {
    local INSTALL_FILE=install-nix.sh
    local OPT_DIR="$SANAGER_INSTALL_DIR/nix"
    local NIX_DIR="/nix"
    local NIX_ETC_DIR="/etc/nix/"
    local NIX_ETC_CONFIG="/etc/nix/nix.conf"

    mkdir $OPT_DIR -p
    cd $OPT_DIR

    # ensure /nix folder exists
    mkdir -m 0755 -p $NIX_DIR
    chown $SCRIPT_EXECUTING_USER $NIX_DIR

    if [ ! -f $INSTALL_FILE ]; then
        local PACKAGE_URL="https://nixos.org/nix/install"
        wgetDownload $PACKAGE_URL -O $INSTALL_FILE

        chmod +x $INSTALL_FILE
        sudo -u $SCRIPT_EXECUTING_USER ./$INSTALL_FILE --daemon # run install file
    fi

    # setup flake feature
    mkdir -p $NIX_ETC_DIR
    > $NIX_ETC_CONFIG # create empty config file
    echo "experimental-features = nix-command flakes" >> $NIX_ETC_CONFIG
    echo "allow-import-from-derivation = true" >> $NIX_ETC_CONFIG

    # manually add nix to current terminal
    # . ~/.nix-profile/etc/profile.d/nix.sh
}

function pkg_zellij {
    local PACKAGES="xclip"
    local OPT_DIR="$SANAGER_INSTALL_DIR/zellij"
    local CONFIG_DIR=~/.config/zellij
    local CURRENT_VERSION="v0.43.1"

    local INSTALL_FILE="zellij-x86_64-unknown-linux-musl.tar.gz"
    local BINARY_URL="https://github.com/zellij-org/zellij/releases/download/$CURRENT_VERSION/$INSTALL_FILE"

    function ensureInstall {
        # download and install package if absent
        if [ -f $INSTALL_FILE ]; then
            return
        fi

        wgetDownload $BINARY_URL
        tar -xzf $INSTALL_FILE

        # TODO: consider using addGlobalEnvVariable instead or create some resusable utility function
        # TODO:
        #    - improve this -> don't insert multiple `export PATH=...` into bashrc file
        #    - manual calling `source ~/.bashrc` is needed in each terminal before usage
        echo "export PATH=\$PATH:$OPT_DIR" >> ~/.bashrc
    }

    function refreshConfiguration {
        # setup configuration
        cp "$SANAGER_DATA_SOURCE_DIR/zellij" "$CONFIG_DIR" -rT

        # pass folder permission to relevant user
        chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_DIR
    }

    mkdir $OPT_DIR -p
    cd $OPT_DIR

    aptGetInstall $PACKAGES
    ensureInstall
    refreshConfiguration
}

# after running this for first time, manually setup /etc/sanoid/sanoid.conf and /etc/systemd/system/syncoind.service
function pkg_zfsLuks {
    local PACKAGES="zfsutils-linux zfs-dkms cryptsetup"

    aptGetInstall $PACKAGES

    # see https://github.com/jimsalterjrs/sanoid/blob/master/INSTALL.md#debianubuntu
    function buildSanoidPackage {
        local OPT_DIR="$SANAGER_INSTALL_DIR/sanoid"
        local SANOID_DEPENDENCIES="debhelper libcapture-tiny-perl libconfig-inifiles-perl pv lzop mbuffer"

        aptGetInstall $SANOID_DEPENDENCIES

        if [ -d $OPT_DIR ]; then
           return
        fi

        git clone https://github.com/jimsalterjrs/sanoid.git $OPT_DIR
        cd $OPT_DIR

        # checkout latest stable release or stay on master for bleeding edge stuff (but expect bugs!)
        #git checkout $(git tag | grep "^v" | tail -n 1)
        git checkout 8d4abf14b2bf8d6b98fc8e163fa9895486e8cdeb # (https://github.com/jimsalterjrs/sanoid/commit/8d4abf14b2bf8d6b98fc8e163fa9895486e8cdeb)
        ln -s packages/debian .
        dpkg-buildpackage -uc -us
        aptGetInstall ../sanoid_*_all.deb

        systemctl enable sanoid --now
    }

    function setupSanoid {
        local CONFIG_NAME=sanoid.conf
        local CONFIG_SOURCE_PATH=$SANAGER_DATA_SOURCE_DIR/sanoid/$CONFIG_NAME
        local CONFIG_TARGET_PATH=/etc/sanoid/$CONFIG_NAME

        if [ -f $CONFIG_TARGET_PATH ]; then
           return
        fi

        cp -rf $CONFIG_SOURCE_PATH $CONFIG_TARGET_PATH

        # manually adjust the config now - /etc/sanoid/sanoid.conf - specificaly for your machine

        systemctl enable sanoid --now
    }

    function setupSyncoid {
        local CONFIG_NAME=syncoid.service
        local CONFIG_SOURCE_PATH=$SANAGER_DATA_SOURCE_DIR/sanoid/$CONFIG_NAME
        local CONFIG_TARGET_PATH=/etc/systemd/system/$CONFIG_NAME

        local CONFIG_NAME_TIMER=syncoid.timer
        local CONFIG_SOURCE_PATH_TIMER=$SANAGER_DATA_SOURCE_DIR/sanoid/$CONFIG_NAME_TIMER
        local CONFIG_TARGET_PATH_TIMER=/etc/systemd/system/$CONFIG_NAME_TIMER

        if [ -f $CONFIG_TARGET_PATH ]; then
           return
        fi

        cp -rf $CONFIG_SOURCE_PATH $CONFIG_TARGET_PATH
        cp -rf $CONFIG_SOURCE_PATH_TIMER $CONFIG_TARGET_PATH_TIMER

        systemctl daemon-reload
        systemctl enable --now syncoid.timer
    }

    buildSanoidPackage
    setupSanoid
    setupSyncoid
}

function pkg_sshClient {
    local PACKAGES="openssh-client"

    aptGetInstall $PACKAGES

    # ensure SSH works even in KittyTerminal and others (don't use their features over SSH
    addAlias ssh "TERM=xterm-256color ssh"
}

function pkg_sshServer {
    local PACKAGES="openssh-server"

    if ! dpkg -s openssh-server; then
        systemctl mask ssh.service # prevent ssh server autostart before it is set (keep maximum security)
    fi
    aptGetInstall $PACKAGES

    local CONFIG_NAME="__sanagerConfig.conf"
    local CONFIG_SOURCE_PATH=$SANAGER_DATA_SOURCE_DIR/sshServer/$CONFIG_NAME
    local CONFIG_TARGET_PATH=/etc/ssh/sshd_config.d/$CONFIG_NAME

    if [ -f $CONFIG_TARGET_PATH ]; then
       return
    fi

    cp -rf $CONFIG_SOURCE_PATH $CONFIG_TARGET_PATH

    systemctl unmask ssh.service
    systemctl start sshd
}

function pkg_kittyTerminal {
    local PACKAGES="kitty"
    local CONFIG_SOURCE_FOLDER=$SANAGER_DATA_SOURCE_DIR/kitty
    local CONFIG_TARGET_PATH=~/.config/kitty

    aptGetInstall $PACKAGES

    if [ -f "$CONFIG_TARGET_PATH/kitty.conf" ]; then
        return
    fi

    mkdir $CONFIG_TARGET_PATH -p
    cp -rp $CONFIG_SOURCE_FOLDER/* $CONFIG_TARGET_PATH/
    chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_TARGET_PATH
}

function pkg_syncthing {
    local PACKAGES="syncthing"
    local CONFIG_SOURCE_FOLDER=$SANAGER_DATA_SOURCE_DIR/syncthing
    local CONFIG_TARGET_PATH=~/.local/state/syncthing
    local CONFIG_XML_PATH=$CONFIG_TARGET_PATH/config.xml

    aptGetInstall $PACKAGES

    if [ -f $CONFIG_XML_PATH ]; then
        return
    fi

    mkdir -p /mnt/syncthing

    syncthing generate --no-default-folder
    local THIS_MACHINE_DEVICE_ID=$(sed -n 's/^    <device id="\([^"]*\)".*/\1/p' $CONFIG_XML_PATH)
    local THIS_MACHINE_NAME=$(uname -n)

    # overwrite generated config
    cat $CONFIG_SOURCE_FOLDER/config.xml \
        | sed "s/\${THIS_MACHINE_DEVICE_ID}/$THIS_MACHINE_DEVICE_ID/g" \
        | sed "s/\${THIS_MACHINE_NAME}/$THIS_MACHINE_NAME/g" \
        > $CONFIG_XML_PATH

    # now manually update config if -> configure listening address, devices, and folders
    # for each Syncthing folder, put symlinks into `/mnt/syncthing/myShareWithMachineXyz` pointing to local folders
    # you want to share

    chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_TARGET_PATH
    chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" ~/.local/state

    # ensure user's deamon doesn't deactivate on logout
    loginctl enable-linger $SCRIPT_EXECUTING_USER

    # TODO: create a helper function for using systemctl as regular user
    sudo -u $SCRIPT_EXECUTING_USER  XDG_RUNTIME_DIR="/run/user/$(id -u $SCRIPT_EXECUTING_USER)" systemctl --user enable syncthing
    sudo -u $SCRIPT_EXECUTING_USER  XDG_RUNTIME_DIR="/run/user/$(id -u $SCRIPT_EXECUTING_USER)" systemctl --user start syncthing
}

function pkg_extrepo {
    local PACKAGES="extrepo"

    aptGetInstall $PACKAGES
}

function pkg_librewolf {
    pkg_extrepo

    local PACKAGES="librewolf"

    if ! isExtrepoRepositoryEnabled librewolf; then
        extrepo enable $PACKAGES
        aptUpdate
    fi
    aptGetInstall $PACKAGES
}

function pkg_ferdium {
    local LATEST_VERSION="7.1.0"
    local DEB_FILE=Ferdium-linux-${LATEST_VERSION}-amd64.deb
    local PACKAGE_URL="https://github.com/ferdium/ferdium-app/releases/download/v${LATEST_VERSION}/$DEB_FILE"

    dpkgDownloadAndInstall ferdium "$DEB_FILE" "$PACKAGE_URL"
}

function pkg_keepass {
    local PACKAGES="keepassxc-minimal"
    local CONFIG_SOURCE_FOLDER=$SANAGER_DATA_SOURCE_DIR/keepassxc
    local CONFIG_TARGET_PATH=~/.config/keepassxc

    aptGetInstall $PACKAGES

    if [ -f "$CONFIG_TARGET_PATH/keepassxc.ini" ]; then
        return
    fi

    mkdir $CONFIG_TARGET_PATH -p
    cp -rp $CONFIG_SOURCE_FOLDER/* $CONFIG_TARGET_PATH/
    chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $CONFIG_TARGET_PATH
}

function pkg_telegram {
    local PACKAGES="telegram-desktop"

    # TODO: uncomment after this bug is resolved and telegram is installable once again https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1115745
    #aptGetInstall $PACKAGES
}

function pkg_solana {
    local OPT_DIR="$SANAGER_INSTALL_DIR/solana"
    SOLANA_REPO_URL=https://api.github.com/repos/anza-xyz/agave/releases/latest

    #... not finished
    return

    #cargo install --git https://github.com/solana-foundation/anchor avm
    #wgetDownload $SOLANA_REPO_URL -O "$OPT_DIR/agave"

    ##see https://solana.com/docs/intro/installation
    ## export PATH=~/.local/share/solana/install/active_release/bin:$PATH
}

function pkg_aiServers {
    if ! isVirtualMachine && [[ $DISABLE_VM_ONLY_PROTECTION == "" ]]; then
        printMsg "Trying to install ai coding tools outside of virtual machine. For security reasons, installing only inside of VM is allowed."
        return
    fi

    function installOllama {
        local INSTALL_FILE="ollama-linux-amd64"
        local PACKAGE_URL="https://ollama.com/download/$INSTALL_FILE.tar.zst"
        local OPT_DIR="$SANAGER_INSTALL_DIR/ollama"
        local LOCAL_FILE_PATH="$OPT_DIR/$INSTALL_FILE"
        local INSTALL_DIR="/opt/ollama"
        local BIN_DIR="$INSTALL_DIR/bin"

        if [ -f "$OPT_DIR/$INSTALL_FILE" ]; then
            return
        fi

        mkdir "$OPT_DIR" -p
        mkdir "$INSTALL_DIR" -p
        wgetDownload "$PACKAGE_URL" -O "$LOCAL_FILE_PATH"

        tar x -C "$INSTALL_DIR" -f "$LOCAL_FILE_PATH"

        echo "export PATH=\$PATH:$BIN_DIR" >> ~/.bashrc
    }

    function installOpenWebUi {
        mkdir -p "$SANAGER_DOCKER_SERVICES"

        cp "$SANAGER_DATA_SOURCE_DOCKER_SERVICES_DIR/docker-compose.openWebUi.yaml" "$SANAGER_DOCKER_SERVICES"
    }

    function installModelTools {
        PACKAGES="llama.cpp-tools-extra"

        # needed packages are currently only in sid -> skip it elsewhere before they go stable
        if ! is_debian_sid; then
            return
        fi

        aptInstall $PACKAGES
    }

    installOllama
    installOpenWebUi
    installModelTools
}

function pkg_aiCodingCli {
    if ! isVirtualMachine && [[ $DISABLE_VM_ONLY_PROTECTION == "" ]]; then
        printMsg "Trying to install ai coding tools outside of virtual machine. For security reasons, installing only inside of VM is allowed."
        return
    fi

    function installClaudeCode {
        local VERSION="2.1.7"
        local INSTALL_FILE="claude"
        local PACKAGE_URL="https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/$VERSION/linux-x64/$INSTALL_FILE"
        local OPT_DIR="$SANAGER_INSTALL_DIR/claudeCode"
        local LOCAL_FILE_PATH="$OPT_DIR/$INSTALL_FILE"

        if [ -f "$OPT_DIR/$INSTALL_FILE" ]; then
            return
        fi

        mkdir "$OPT_DIR" -p

        wgetDownload "$PACKAGE_URL" -O "$LOCAL_FILE_PATH"
        chmod +x "$LOCAL_FILE_PATH"
        sudo -u "$SCRIPT_EXECUTING_USER" "$LOCAL_FILE_PATH" install latest
    }

    function installAgentZero {
        docker pull agent0ai/agent-zero:latest
    }

    installClaudeCode
    installAgentZero

    # TODO:
    # - gsd (https://github.com/glittercowboy/get-shit-done)
    # - Shotgun (https://github.com/shotgun-sh/shotgun)
}

function pkg_benchmarkingPrerequisities {
    local PACKAGES=`listBenchmarkingDependencies`

    aptGetInstall $PACKAGES
}

function pkg_forgejo {
    local PACKAGES="forgejo-sqlite"
    local REPO_ROW="deb https://code.forgejo.org/api/packages/apt/debian stable main"
    local REPO_KEY_URL="https://code.forgejo.org/api/packages/apt/debian/repository.key"
    local CONFIG_FILE_PATH=/etc/forgejo/app.ini

    function fillSecretToConfig {
        local SECRET_NAME="$1"
        local PLACEHOLDER="__${SECRET_NAME}__"
        local VALUE=`forgejo generate secret "$SECRET_NAME"`
        local ESCAPED_VALUE=$(printf '%s' "$VALUE" | sed -e 's/[&/\]/\\&/g')

        sed -i "s/${PLACEHOLDER}/${ESCAPED_VALUE}/" "$CONFIG_FILE_PATH"
    }

    function setupConfig {
        SECRET_NAMES=("SECRET_KEY" "INTERNAL_TOKEN" "JWT_SECRET")

        cp "$SANAGER_DATA_SOURCE_DIR/forgejo/app.ini" "$CONFIG_FILE_PATH"

        for SECRET_NAME in "${SECRET_NAMES[@]}"; do
            fillSecretToConfig "$SECRET_NAME"
        done
    }

    function setupAdmin {
        sudo -u forgejo forgejo migrate --config "$CONFIG_FILE_PATH"
        sudo -u forgejo forgejo admin user create \
            --config "$CONFIG_FILE_PATH" \
            --username sanager \
            --password sanager \
            --email sanager@sanager.sanager \
            --admin

        printMsg "Dummy admin for Forgejo created. Update admin account manually."
        printMsg "Edit admin account (e-mail, name, password) in web UI - \`Site Administration -> User Accounts\`"
    }

    addAptRepository forgejo "$REPO_ROW" "$REPO_KEY_URL"
    aptGetInstall $PACKAGES

    # config doesn't exist or contains only comments and empty lines?
    if [[ ! -f "$CONFIG_FILE_PATH" ]] || ! grep -qE '^[[:space:]]*[^#;[:space:]]' "$CONFIG_FILE_PATH"; then
        setupConfig
        setupAdmin

        systemctl restart forgejo
    fi
}

function pkg_terraform {
    local PACKAGES="terraform"
    local REPO_ROW="deb https://apt.releases.hashicorp.com $NOWADAYS_DEBIAN_VERSION main"
    local REPO_KEY_URL="https://apt.releases.hashicorp.com/gpg"

    addAptRepository terraform "$REPO_ROW" "$REPO_KEY_URL"
    aptGetInstall $PACKAGES
}

# TODO:
# - IMPORTANT!!!
#   - create apt policy file in preferences.d/ for each added repository
#   - save hash(es) (Merkle Tree?) of all used/downloaded gpg keys in this repository so any changes are spotted
# - reenable lamp (maybe a fix for mysql password init problems will be needed)
# - Element instant messaging
# - teamviewer (?)
# - check `logseq` if it's valid replacement to obsidian
# - NextCloud or OwnCloud or something similar
# - consider using `wmctrl` to create script(s) for starting all usual programs on specific desktop workspace(s)
# - opendoas + rework this script to use it - should be simple, but replacement for `sudo -E` usage must be found first
# - rename install functions in cookbook - there is a problem with a install function, for example, `yarn` and the utility of same name
#   if you call `yarn` inside of cookbook, you will mistakenly call install function + you can cause infinite loop when calling
#   `yarn` the utility inside of `yarn` the install function (same situation will dotnet, syncthing, etc)
# - create utility function `runAsRegularUser userName commandToRun...` that will abstract `sudo -u ...` and `sudo -u sh -c ...`
# - unite wgetDownload calls - make it download files to sanager install dir, make calls use same number of parameters, etc.
#   - add new feature that will check if file is already downloaded and skip the download if it's so - bacically move this
#     this behaviour into the function instead of doing it on each/most call of this function
# - NICE TO HAVE - autocomplete/suggestion in bash when calling `sudo -E ./systemInstall.sh XXX [YYY]`
# - ensure that `apt-get dist-upgrade -y` doesn't install broken packages as reported by `apt-listbugs` during `apt-get dist-upgrade`
#   - create a new function that somehow upgrades everything except broken packages reported by `apt-listbugs`
# - save/load prefered applications / file associations and make it easily editable
# - unite calling of pattern `mkdir $XXX && doSomething $XXX `chown -R "$SCRIPT_EXECUTING_USER:$SCRIPT_EXECUTING_USER" $XXX`
# - create a mechanism for installing binary files -> look at zellij and lazydocker -> it likely should create
#   `/opt/__sanager/bin`, link or add binaries there, and add it to PATH via `.bashrc`
# - isolate Steam from rest of system - it's proprietary software installing other proprietary system
# - remote desktop (http://guacamole.incubator.apache.org/ or https://rustdesk.com/)
