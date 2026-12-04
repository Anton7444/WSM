#include "wsm/host_probe.hpp"
#include "wsm/vm_manager.hpp"

#include <iostream>
#include <string>

#define WSM_CHECK(cond) do { \
    if (!(cond)) { \
        std::cerr << "CHECK FAILED at line " << __LINE__ << ": " #cond "\n"; \
        return 1; \
    } \
} while (0)

int main() {
    std::cout << "[test] 1. Host arch detection & JSON serialization...\n";
    const std::string arch = wsm::core::detect_host_arch();
    WSM_CHECK(!arch.empty() && arch != "unknown");

    wsm::core::HostSystemReport rep{};
    rep.os_version = "Windows 11 (Build 26100)";
    rep.host_arch = "arm64";
    rep.is_arm64_host = true;
    rep.cpu_name = "Snapdragon(R) X Plus - X1P64100";
    const std::string json = wsm::core::host_report_to_json(rep);
    WSM_CHECK(json.find("\"host_arch\": \"arm64\"") != std::string::npos);
    WSM_CHECK(json.find("\"is_arm64_host\": true") != std::string::npos);

    std::cout << "[test] 2. VmManager ARM64 guest command generation...\n";
    wsm::core::VmManager vm;
    wsm::core::VmConfig arm_cfg;
    arm_cfg.guest_arch = wsm::core::GuestArch::Arm64;
    arm_cfg.qemu_binary = wsm::core::default_qemu_binary(wsm::core::GuestArch::Arm64);
    arm_cfg.enable_whpx = true;
    const std::string arm_cmd = vm.build_qemu_command(arm_cfg);
    WSM_CHECK(arm_cmd.find("qemu-system-aarch64.exe") != std::string::npos);
    WSM_CHECK(arm_cmd.find("-machine vmapple,uuid=") != std::string::npos);
    WSM_CHECK(arm_cmd.find("vmapple-virtio-blk-pci,variant=root,drive=root") != std::string::npos);
    WSM_CHECK(arm_cmd.find("reims-graphics-pci,id=gfx") != std::string::npos);
    WSM_CHECK(arm_cmd.find("addr=0x120000000,force-raw=on") != std::string::npos);
    if (wsm::core::is_arm64_windows_host()) {
        WSM_CHECK(arm_cmd.find("-accel whpx") != std::string::npos);
    } else {
        WSM_CHECK(arm_cmd.find("-accel tcg,thread=multi") != std::string::npos);
    }

    std::cout << "[test] 3. VmManager x86_64 guest command generation...\n";
    wsm::core::VmConfig x64_cfg;
    x64_cfg.guest_arch = wsm::core::GuestArch::X86_64;
    const std::string x64_cmd = vm.build_qemu_command(x64_cfg);
    WSM_CHECK(x64_cmd.find("qemu-system-x86_64.exe") != std::string::npos);
    WSM_CHECK(x64_cmd.find("-machine q35") != std::string::npos);
    if (wsm::core::is_arm64_windows_host()) {
        WSM_CHECK(x64_cmd.find("-accel tcg,thread=multi") != std::string::npos);
    } else {
        WSM_CHECK(x64_cmd.find("-accel whpx") != std::string::npos);
    }

    std::cout << "All ARM64 / Snapdragon X Plus unit tests passed.\n";
    return 0;
}
