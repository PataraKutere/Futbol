# A deliberately separate software-Vulkan stack for the one radar test.
# LLVM 20/22 on the Ubuntu runner hangs during Godot teardown even after
# every pixel assertion and GPU cleanup, so use the locally verified Mesa
# 25.0.7 / LLVM 19.1.7 combination from Debian 13 (trixie).
FROM debian:trixie-slim
RUN apt-get update -qq  && apt-get install --no-install-recommends -y       mesa-vulkan-drivers=25.0.7-2+deb13u1       libllvm19=1:19.1.7-3+b1       libvulkan1=1.4.309.0-1       xvfb=2:21.1.16-1.3+deb13u4       xserver-common=2:21.1.16-1.3+deb13u4       libgl1 libx11-6 libx11-xcb1 libxcursor1 libxrandr2 libxi6       libxinerama1 libfontconfig1 libxkbcommon0 libxext6 libxrender1       libxfixes3 libxss1 libwayland-client0 libasound2t64 libpulse0  && rm -rf /var/lib/apt/lists/*
