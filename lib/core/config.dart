class Config {
  // Retrieve the backend URL from the environment, defaulting to local Vercel dev.
  // Usage: flutter run --dart-define=BACKEND_URL="https://your-backend.vercel.app"
  static const String backendUrl = String.fromEnvironment(
    'BACKEND_URL',
    defaultValue: "http://localhost:3000",
  );

  static const bool useAgenticMode = true;
}

class PlayerPhysicsConfig {
  static const double maxRunSpeed = 200;
  static const double acceleration = 1800;
  static const double groundFriction = 2400;
  static const double airAcceleration = 900;
  static const double airFriction = 300;

  static const double gravity = 2400;
  static const double jumpVelocity = -900;
  static const double maxFallSpeed = 1400;
  static const double fallDeathY = 320.0;

  static const double coyoteTime = 0.15;
  static const double jumpBufferTime = 0.20;
  static const double variableJumpCutMultiplier = 0.40;

  static const double dashSpeed = 420;
  static const double dashDuration = 0.16;
  static const double dashCooldown = 0.45;
}
