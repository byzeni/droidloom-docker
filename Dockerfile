FROM ubuntu:26.04 AS droidloom
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl
COPY droidloom.env /
COPY rootfs/usr/local/bin/fetch-deb /usr/local/bin/
RUN . /droidloom.env \
 && mkdir /out \
 && fetch-deb "$RUNTIME_DEB" "$RUNTIME_SHA256" /out \
 && fetch-deb "$IMAGE_DEB" "$IMAGE_SHA256" /out

FROM ubuntu:26.04
RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      adb ca-certificates curl dbus-user-session e2fsprogs erofs-utils fonts-dejavu-core fuzzel \
      iproute2 iptables jq kmod libdrm2 libegl1 libgbm1 libgl1-mesa-dri libgles2 libpam-systemd \
      libpipewire-0.3-0t64 libvulkan1 libwayland-client0 libxkbcommon0 mesa-vulkan-drivers \
      nftables novnc pipewire pkexec polkitd python3 sway systemd systemd-sysv tar uidmap waybar \
      wayvnc websockify wf-recorder wireplumber zstd \
 && rm -rf /var/lib/apt/lists/*

COPY --from=droidloom /out /
COPY rootfs /
COPY droidloom.env /etc/droidloom.env

# Droidloom's Wayland client holds the output power control exclusively, and
# wayvnc waits for it forever before it captures anything. This copy never finds
# the protocol and starts capturing right away.
RUN sed 's/zwlr_output_power_manager_v1/zwlr_output_power_managerXv1/g' \
      /usr/bin/wayvnc > /usr/local/bin/wayvnc \
 && chmod 755 /usr/local/bin/wayvnc

RUN userdel --remove ubuntu \
 && useradd --uid 1000 --home-dir /data/home --no-create-home --shell /bin/bash droid \
 && echo 'droid:100000:100000' | tee /etc/subuid > /etc/subgid \
 && mkdir -p /var/lib/systemd/linger && touch /var/lib/systemd/linger/droid \
 && for image in system system_ext product; do \
      ln -s "/data/base/images/$image.img" /usr/lib/droidloom/images/images/; \
    done \
 && ln -s vnc.html /usr/share/novnc/index.html \
 && echo '{"autoconnect": true, "resize": "scale"}' > /usr/share/novnc/defaults.json \
 && systemctl mask systemd-udevd.service systemd-modules-load.service systemd-sysctl.service \
      systemd-resolved.service systemd-networkd.service systemd-timesyncd.service \
      getty.target console-getty.service \
 && systemctl enable adb-proxy.socket \
 && systemctl --global enable sway.service wayvnc.service novnc.service waybar.service \
      android.service

VOLUME /data
EXPOSE 5555 6080
STOPSIGNAL SIGRTMIN+3
HEALTHCHECK --start-period=10m CMD pgrep -x system_server
ENTRYPOINT ["entrypoint"]
