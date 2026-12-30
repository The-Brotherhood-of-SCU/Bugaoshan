package io.github.the_brotherhood_of_scu.bugaoshan.liveactivity

import android.os.Build

/**
 * 实时通知平台识别：仅用于探针页展示文案（原子岛 / 灵动胶囊 / 原生实时通知）。
 * 通知投递只区分 vivo OriginOS 例外路径与原生 Android 通用路径。
 */
object LiveUpdatePlatform {
    const val FLAVOR_ORIGIN = "origin"
    const val FLAVOR_MAGIC = "magic"
    const val FLAVOR_ANDROID = "android"

    /**
     * 当前设备的实时通知平台标识：
     * - [FLAVOR_ORIGIN]：vivo / iQOO 的 OriginOS；
     * - [FLAVOR_MAGIC]：荣耀 MagicOS 8+（灵动胶囊）；
     * - [FLAVOR_ANDROID]：其他原生 Android。
     */
    fun flavor(): String {
        if (isHonorMagicOs()) return FLAVOR_MAGIC
        if (isVivoOriginOs()) return FLAVOR_ORIGIN
        return FLAVOR_ANDROID
    }

    /** 荣耀 MagicOS 8.0 起提供灵动胶囊；更早的 Magic UI 归入通用原生文案。 */
    fun isHonorMagicOs(): Boolean {
        return honorMagicOsMajor()?.let { it >= 8 } ?: false
    }

    /**
     * 荣耀 MagicOS 11 起由系统直接消费 Android 原生实时通知字段；8~10 仍需要
     * notification.live.* 厂商扩展字段才能被识别为灵动胶囊。
     */
    fun isHonorMagicOsNativeLive(): Boolean {
        return honorMagicOsMajor()?.let { it >= 11 } ?: false
    }

    private fun honorMagicOsMajor(): Int? {
        val magicVersion = systemProperty("ro.build.version.magic")
        if (magicVersion.isBlank()) return null
        return Regex("(\\d+)").find(magicVersion)?.groupValues?.get(1)?.toIntOrNull()
    }

    /** vivo / iQOO 的 OriginOS（原子岛）。Funtouch OS 等其他 vivo 系统不算。 */
    fun isVivoOriginOs(): Boolean {
        val manufacturer = Build.MANUFACTURER.orEmpty().lowercase()
        val brand = Build.BRAND.orEmpty().lowercase()
        val isVivoFamily = manufacturer.contains("vivo") || brand.contains("vivo") ||
            manufacturer.contains("iqoo") || brand.contains("iqoo")
        if (!isVivoFamily) return false
        // OriginOS 7 实机：ro.vivo.os.build.display.id=OriginOS 7，
        // 但 ro.vivo.os.name 仍为 Funtouch（兼容基座），不能据此误判为 Funtouch OS。
        val displayId = systemProperty("ro.vivo.os.build.display.id")
        if (displayId.isNotBlank()) return displayId.contains("origin", ignoreCase = true)
        return systemProperty("ro.vivo.os.name").contains("origin", ignoreCase = true)
    }

    private fun systemProperty(key: String): String = try {
        val clazz = Class.forName("android.os.SystemProperties")
        val getter = clazz.getMethod("get", String::class.java)
        (getter.invoke(null, key) as? String).orEmpty()
    } catch (_: Throwable) {
        ""
    }
}
