"""Open Image Denoise: whether it is here, and fetching it from formai-binaries (0.8.0)."""

import os
import shutil
import sys
import tarfile
import tempfile
import time
import zipfile
from pathlib import Path

from fastapi import APIRouter

from app.routers.cad import FetchError, cache_dir, download, host_triple, sha256_file

RELEASE = "2.5.1"
TAG = f"oidn-{RELEASE}"
BASE = "https://github.com/nodemode-dev/formai-binaries/releases/download"
UPSTREAM = f"https://github.com/RenderKit/oidn/releases/download/v{RELEASE}"
CHUNK = 1 << 20

RECORD = {
    "schema": 2,
    "program": "openimagedenoise",
    "release": RELEASE,
    "licence": "Apache-2.0",
    "documents": {
        "LICENSE.txt": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30",
        "third-party-programs.txt": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f",
        "third-party-programs-oneTBB.txt": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c",
    },
    "source": {
        "upstream": [
            {
                "name": "Intel Open Image Denoise",
                "version": RELEASE,
                "licence": "Apache-2.0",
                "url": f"{UPSTREAM}/oidn-{RELEASE}.src.tar.gz",
                "sha256": "e71fd043a70f1cc80e301d1b90df6c1f536098c4dd94baa612742f6db3369c36",
            }
        ],
        "asset": f"oidn-{RELEASE}.src.tar.gz",
    },
    "upstream_release": UPSTREAM,
    "targets": {
        "x86_64-unknown-linux-gnu": {
            "archive": "oidn-2.5.1.x86_64.linux.tar.gz",
            "archive_sha256": "743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6",
            "archive_bytes": 66613458,
            "folder": "oidn-2.5.1.x86_64.linux",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.so.2",
            "libraries_found_by": "RPATH $ORIGIN/../lib in every library; the core loads the device modules from its own folder",
            "minimum_os": "Linux x86_64 with glibc 2.27 and libstdc++ from GCC 7 (GLIBCXX_3.4.22)",
            "system_libraries_needed": ["libc.so.6", "libm.so.6", "libdl.so.2", "libpthread.so.0", "librt.so.1", "libstdc++.so.6", "libgcc_s.so.1", "libcuda.so.1 (CUDA device only, from the NVIDIA driver)", "libamdhip64.so.7 (HIP device only, from ROCm)"],
            "files": [
                {"path": "lib/libOpenImageDenoise.so.2.5.1", "sha256": "8f8b88740eb4bec96c0d0aa84ad54758b3732ed4529ee77af7892e7df618ef79", "bytes": 124496},
                {"path": "lib/libOpenImageDenoise.so.2", "sha256": "8f8b88740eb4bec96c0d0aa84ad54758b3732ed4529ee77af7892e7df618ef79", "bytes": 124496, "link": "libOpenImageDenoise.so.2.5.1"},
                {"path": "lib/libOpenImageDenoise_core.so.2.5.1", "sha256": "34282521f0456c67e1005a1b2c29b65845223af354f173c0e7993c545cab033e", "bytes": 50659544},
                {"path": "lib/libOpenImageDenoise_device_cpu.so.2.5.1", "sha256": "9d43cabeaba31afe9d571c449625d76cf35b72398b7138204c41a688fbb50d11", "bytes": 694744},
                {"path": "lib/libOpenImageDenoise_device_cuda.so.2.5.1", "sha256": "c66a2a012c66ca014af87bccbcba24784879396b5c9f2b8cff0506e3b5965109", "bytes": 3424344},
                {"path": "lib/libOpenImageDenoise_device_hip.so.2.5.1", "sha256": "4a27a257d2351594b106c68638ee67e4961d8294ed4a5d2a4b59180b8e55fa58", "bytes": 12831328},
                {"path": "lib/libtbb.so.12.19", "sha256": "2c1fcbc65a33771a5e02a201734774252528e10f57cef9e2f902fe209c0319e1", "bytes": 4462408},
                {"path": "lib/libtbb.so.12", "sha256": "2c1fcbc65a33771a5e02a201734774252528e10f57cef9e2f902fe209c0319e1", "bytes": 4462408, "link": "libtbb.so.12.19"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "aarch64-apple-darwin": {
            "archive": "oidn-2.5.1.arm64.macos.tar.gz",
            "archive_sha256": "98e0aca8e7ab69e9f4f0191582a500fd8b0d9085d68662f18ab6469e934a6efd",
            "archive_bytes": 51382095,
            "folder": "oidn-2.5.1.arm64.macos",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.2.dylib",
            "libraries_found_by": "install names @rpath/... with LC_RPATH @loader_path/../lib",
            "minimum_os": "macOS 11",
            "system_libraries_needed": ["/usr/lib/libc++.1.dylib", "/usr/lib/libSystem.B.dylib", "/usr/lib/libobjc.A.dylib", "Accelerate, Foundation, CoreFoundation, Metal, MetalPerformanceShaders, MetalPerformanceShadersGraph frameworks"],
            "files": [
                {"path": "lib/libOpenImageDenoise.2.5.1.dylib", "sha256": "c735579f570f32659f2626cb7165bb0d81a3d1284f93e1eb6d4037971d05789e", "bytes": 173712},
                {"path": "lib/libOpenImageDenoise.2.dylib", "sha256": "c735579f570f32659f2626cb7165bb0d81a3d1284f93e1eb6d4037971d05789e", "bytes": 173712, "link": "libOpenImageDenoise.2.5.1.dylib"},
                {"path": "lib/libOpenImageDenoise_core.2.5.1.dylib", "sha256": "9089529de33c3d5e0fd070e5aa0659e5b672b2d510e2944943f83c7bb9343537", "bytes": 51017392},
                {"path": "lib/libOpenImageDenoise_device_cpu.2.5.1.dylib", "sha256": "68b9900563aa68d89e55a16d2a1dc22e41a8f6efa20c9aae7ac21008650db23b", "bytes": 336752},
                {"path": "lib/libOpenImageDenoise_device_metal.2.5.1.dylib", "sha256": "d99601ff78c96a7eb6ca93bb2dc7ecf1aa1599a645fcbb4376ac2380069eb811", "bytes": 254816},
                {"path": "lib/libtbb.12.19.dylib", "sha256": "1fbe446c604e4b390d1dcdee0ba8b6b78358bf3cad9357a86dc3ffa01c923e3c", "bytes": 370032},
                {"path": "lib/libtbb.12.dylib", "sha256": "1fbe446c604e4b390d1dcdee0ba8b6b78358bf3cad9357a86dc3ffa01c923e3c", "bytes": 370032, "link": "libtbb.12.19.dylib"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "x86_64-apple-darwin": {
            "archive": "oidn-2.5.1.x86_64.macos.tar.gz",
            "archive_sha256": "a4341639005a33ce0d944bd7c771ce34de1465be7eb3189b7c3b5b0064429832",
            "archive_bytes": 51748390,
            "folder": "oidn-2.5.1.x86_64.macos",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.2.dylib",
            "libraries_found_by": "install names @rpath/... with LC_RPATH @loader_path/../lib",
            "minimum_os": "macOS 10.11",
            "system_libraries_needed": ["/usr/lib/libc++.1.dylib", "/usr/lib/libSystem.B.dylib"],
            "files": [
                {"path": "lib/libOpenImageDenoise.2.5.1.dylib", "sha256": "4e3072b0a75bfb20a12848bedc058f0fa9ba3c086cf1988ab0fdf964ae18254f", "bytes": 141504},
                {"path": "lib/libOpenImageDenoise.2.dylib", "sha256": "4e3072b0a75bfb20a12848bedc058f0fa9ba3c086cf1988ab0fdf964ae18254f", "bytes": 141504, "link": "libOpenImageDenoise.2.5.1.dylib"},
                {"path": "lib/libOpenImageDenoise_core.2.5.1.dylib", "sha256": "428d0e01331c52e8c38f28fa5a97367b37b96febdc8b0bf5ecb87adf680ba233", "bytes": 51253936},
                {"path": "lib/libOpenImageDenoise_device_cpu.2.5.1.dylib", "sha256": "32e8a0aa264a87c4b930a23fe55004957392fea70126fd66e16512882306c7fd", "bytes": 612208},
                {"path": "lib/libtbb.12.19.dylib", "sha256": "1b0bcc0747dc23a809d1db03f35ac8423c55f6f1fd89b164da348a3c2c0a1e63", "bytes": 483856},
                {"path": "lib/libtbb.12.dylib", "sha256": "1b0bcc0747dc23a809d1db03f35ac8423c55f6f1fd89b164da348a3c2c0a1e63", "bytes": 483856, "link": "libtbb.12.19.dylib"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "x86_64-pc-windows-msvc": {
            "archive": "oidn-2.5.1.x64.windows.zip",
            "archive_sha256": "f11f91bc072a5e3a564515724cb72ab8fcfbc445c84a84c197ff9b16cc01396f",
            "archive_bytes": 56619412,
            "folder": "oidn-2.5.1.x64.windows",
            "library_dir": "bin",
            "library": "bin/OpenImageDenoise.dll",
            "libraries_found_by": "the DLL's own folder (LoadLibraryEx with LOAD_WITH_ALTERED_SEARCH_PATH); the core loads the device modules from its own folder",
            "minimum_os": "Windows 10 x64 with the Visual C++ 2015-2022 runtime (VCRUNTIME140_1.dll)",
            "system_libraries_needed": ["KERNEL32.dll", "MSVCP140.dll", "VCRUNTIME140.dll", "VCRUNTIME140_1.dll", "api-ms-win-crt-*.dll", "nvcuda.dll (CUDA device only)", "amdhip64 (HIP device only)"],
            "files": [
                {"path": "bin/OpenImageDenoise.dll", "sha256": "64ceb78b1e10342a5323ead6f346d7f2b2e1c69fe17c399bebbcef3df26bed16", "bytes": 190384},
                {"path": "bin/OpenImageDenoise_core.dll", "sha256": "18557e4424297ed892f2a0285dd565ec9065234a84bac1b84d16fd995371a422", "bytes": 50634160},
                {"path": "bin/OpenImageDenoise_device_cpu.dll", "sha256": "e22617f115ae4056c3417983545aebed1d75ac7c1baca086c39d18a84bf47d78", "bytes": 663984},
                {"path": "bin/OpenImageDenoise_device_cuda.dll", "sha256": "2216a1f96ae5c1c0b0a879b6a1f6c5fdaee409473dafb96751b1c27c29d321ba", "bytes": 3251632},
                {"path": "bin/OpenImageDenoise_device_hip.dll", "sha256": "8eeca7e5d2a1a07e48d1b7d52821c1d3fb7b51a6a87decfa400545250e1b1385", "bytes": 14472624},
                {"path": "bin/tbb12.dll", "sha256": "454ea95817cd33b837540bbfe21f6bf415f6fbf2ad712c2353896d17492e763d", "bytes": 352144},
                {"path": "doc/LICENSE.txt", "sha256": "3ddf9be5c28fe27dad143a5dc76eea25222ad1dd68934a047064e56ed2fa40c5", "bytes": 11560},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "c4e2b169bc786e478a914aea11f19f2ef4c0985c1b61e2154e8deb42b92591b6", "bytes": 11828},
            ],
        },
    },
}

router = APIRouter(prefix="/api/denoise", tags=["denoise"])


def oidn_dir() -> Path:
    return cache_dir() / "formshot" / "oidn"


def sources(archive: str) -> list[str]:
    mirror = os.environ.get("FORMSHOT_OIDN_RELEASE_URL", "").strip().rstrip("/")
    if mirror:
        return [f"{mirror}/{archive}"]
    return [f"{BASE}/{TAG}/{archive}", f"{UPSTREAM}/{archive}"]


def target_of(triple: str) -> dict:
    target = RECORD["targets"].get(triple)
    if not isinstance(target, dict):
        have = ", ".join(sorted(RECORD["targets"])) or "none"
        raise FetchError(f"Open Image Denoise {RELEASE} has no build for this computer ({triple}); it has {have}. Nothing was downloaded.")
    return target


def published() -> dict:
    triple = host_triple()
    out = {"tag": TAG, "release": RELEASE, "triple": triple, "licence": RECORD["licence"]}
    try:
        target = target_of(triple)
    except FetchError as error:
        out.update(available=False, reason=str(error))
        return out
    files = target["files"]
    out.update(
        available=True,
        archive=target["archive"],
        archive_bytes=target["archive_bytes"],
        sources=sources(target["archive"]),
        files=len(files),
        bytes=sum(int(f["bytes"]) for f in files if not f.get("link")),
        minimum_os=target["minimum_os"],
    )
    return out
