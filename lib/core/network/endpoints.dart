class Endpoints {
  // Auth
  static const String register = '/auth/register';
  static const String login    = '/auth/login';
  static const String logout   = '/auth/logout';
  static const String me       = '/auth/me';
  static const String kyc      = '/auth/kyc';

  // Wallet
  static const String walletBalance      = '/wallet';
  static const String walletTransactions = '/wallet/transactions';
  static const String deposit            = '/wallet/deposit';
  static const String withdraw           = '/wallet/withdraw';

  // Games
  static const String games       = '/games';
  static const String joinGame    = '/games/join';
  static const String gameResult  = '/games/result';
  static const String leaderboard = '/leaderboard';
  static String leaveGame(int gameId) => '/games/$gameId/leave';
  static String exitGame(int gameId)  => '/games/$gameId/exit';
  static String startGame(int gameId) => '/games/$gameId/start';
  static String rollDice(int gameId)  => '/games/$gameId/roll';
  static String movePawn(int gameId)  => '/games/$gameId/move';
  static String skipTurn(int gameId)  => '/games/$gameId/skip';
}
