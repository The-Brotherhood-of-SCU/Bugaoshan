/// 加载错误类型（纯数据，供 services 与 UI 共用，不依赖 Flutter）。
enum LoadErrorType {
  sessionExpired,
  loadFailed,
  networkError,
  campusNetworkRequiredAtNight,
  campusNetworkRequired,
  rateLimited,
  ccylActivityLoadFailed,
  ccylBindFailed,
  notLoggedIn,

  /// 本科教务子系统拒绝已建立的统一认证会话（重认证自愈后仍被踢回登录页）：
  /// 多半该子系统没有此账号（研究生账号），重登录无法解决。
  undergradOnly,
}
