class ProtectedApp {
  final String name;
  final int dailyLimitMinutes;
  bool isProtectionEnabled;

  ProtectedApp({
    required this.name,
    required this.dailyLimitMinutes,
    required this.isProtectionEnabled,
  });

  void displayDetails() {
    print('Application: $name');
    print('Daily limit: $dailyLimitMinutes minutes');
    print('Protection enabled: $isProtectionEnabled');
    print('-------------------------');
  }
}

int calculateRemainingTime(int limit, int used) {
  return limit - used;
}

void main() {
  // Variables
  String appName = 'Roblox Guard';
  int dailyLimit = 120;
  bool protectionEnabled = true;

  print(appName);
  print('Daily limit: $dailyLimit minutes');

  // Create an object
  ProtectedApp roblox = ProtectedApp(
    name: 'Roblox',
    dailyLimitMinutes: dailyLimit,
    isProtectionEnabled: protectionEnabled,
  );

  // Call a class method
  roblox.displayDetails();

  // Call a function
  int remainingTime = calculateRemainingTime(120, 45

  print('Remaining time: $remainingTime minutes');
}
