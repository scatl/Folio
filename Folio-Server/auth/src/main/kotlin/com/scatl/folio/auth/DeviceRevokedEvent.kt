package com.scatl.folio.auth

/** 某台设备被注销；经 SSE 推给仍在线的客户端，匹配 deviceId 后应立即退出。 */
data class DeviceRevokedEvent(
    val userId: Long,
    val deviceId: String,
)
