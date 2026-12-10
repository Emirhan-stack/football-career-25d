import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../models/match.dart';

enum BoundaryOutcome {
  none,
  homeGoal,
  awayGoal,
  cornerHome,
  cornerAway,
}

/// Pure Dart physics engine operating strictly in 2D pitch coordinates + Z height.
class PhysicsEngine {
  final math.Random _rng;

  PhysicsEngine({math.Random? random}) : _rng = random ?? math.Random();

  void stepPlayers(MatchState state, double dt) {
    for (final p in state.players) {
      p.tackleCooldown = math.max(0.0, p.tackleCooldown - dt);
      p.kickCooldown = math.max(0.0, p.kickCooldown - dt);

      final target = p.moveTarget;
      var desiredVel = Vec2.zero;

      if (target != null) {
        final toTarget = target - p.position;
        final dist = toTarget.length;
        if (dist > 0.14) {
          final speedFactor = (p.player.speed / 100.0).clamp(0.45, 1.0);
          final staminaFactor = 0.72 + 0.28 * p.staminaRemaining;
          final baseSpeed = GameConfig.minPlayerSpeed +
              (GameConfig.maxPlayerSpeed - GameConfig.minPlayerSpeed) *
                  speedFactor;
          final maxSpeed = baseSpeed * staminaFactor;
          final arrivalScale = dist < 1.0 ? (0.4 + 0.6 * dist) : 1.0;
          desiredVel = toTarget.normalized() * (maxSpeed * arrivalScale);
          p.facing = toTarget.normalized();
        } else {
          p.moveTarget = null;
          p.isPressingGoal = false;
        }
      }

      // Smooth velocity steering
      final blend = (GameConfig.playerAcceleration * dt).clamp(0.0, 1.0);
      p.velocity = p.velocity.lerp(desiredVel, blend);
      p.position = _clampPlayerToPitch(p.position + p.velocity * dt);

      final speed = p.velocity.length;
      if (speed > 0.35) {
        p.animTime += dt * (1.2 + speed * 0.45);
        final drainRate = (0.0045 - (p.player.stamina / 100.0) * 0.0022)
            .clamp(0.0015, 0.005);
        p.staminaRemaining = (p.staminaRemaining - drainRate * dt).clamp(0.35, 1.0);
      } else {
        p.staminaRemaining = (p.staminaRemaining + 0.003 * dt).clamp(0.35, 1.0);
      }
    }

    _resolvePlayerCollisions(state.players);
  }

  void _resolvePlayerCollisions(List<MatchPlayerState> players) {
    final minDist = GameConfig.playerRadius * 2.0;
    final minDistSq = minDist * minDist;

    for (var i = 0; i < players.length; i++) {
      for (var j = i + 1; j < players.length; j++) {
        final a = players[i];
        final b = players[j];
        final delta = b.position - a.position;
        final distSq = delta.lengthSquared;
        if (distSq > 1e-6 && distSq < minDistSq) {
          final dist = math.sqrt(distSq);
          final overlap = (minDist - dist) * 0.5;
          final normal = delta / dist;
          a.position = _clampPlayerToPitch(a.position - normal * overlap);
          b.position = _clampPlayerToPitch(b.position + normal * overlap);
        }
      }
    }
  }

  BoundaryOutcome stepBall(MatchState state, double dt) {
    final ball = state.ball;
    final ownerId = ball.ownerPlayerId;

    if (ownerId != null) {
      final owner = state.findPlayerById(ownerId);
      if (owner != null) {
        final dribbleOffset = owner.facing.normalized() * 0.58;
        final targetXY = owner.position + dribbleOffset;
        ball.position = Vec3(targetXY.x, targetXY.y, 0.0);
        ball.velocity = Vec3(owner.velocity.x, owner.velocity.y, 0.0);
        ball.spinPhase += owner.velocity.length * dt * 2.2;
        return _checkGoalOrBounds(state);
      } else {
        ball.ownerPlayerId = null;
      }
    }

    // Free ball 3D kinematics
    var vx = ball.velocity.x;
    var vy = ball.velocity.y;
    var vz = ball.velocity.z;

    if (ball.position.z > 0.01 || vz > 0.01) {
      vz -= GameConfig.gravity * dt;
      final airFactor = math.max(0.0, 1.0 - GameConfig.airDrag * dt);
      vx *= airFactor;
      vy *= airFactor;
    } else {
      final groundFactor = math.max(0.0, 1.0 - GameConfig.groundFriction * dt);
      vx *= groundFactor;
      vy *= groundFactor;
      if (Vec2(vx, vy).length < 0.08) {
        vx = 0.0;
        vy = 0.0;
      }
    }

    var nx = ball.position.x + vx * dt;
    var ny = ball.position.y + vy * dt;
    var nz = ball.position.z + vz * dt;

    if (nz <= 0.0) {
      nz = 0.0;
      if (vz < -1.1) {
        vz = -vz * GameConfig.bounceRestitution;
      } else {
        vz = 0.0;
      }
    }

    // Sideline cushion keep-in-play for fast 5v5 arcade flow
    if (ny < 0.25) {
      ny = 0.25;
      vy = vy.abs() * 0.65;
    } else if (ny > PitchConstants.width - 0.25) {
      ny = PitchConstants.width - 0.25;
      vy = -vy.abs() * 0.65;
    }

    ball.position = Vec3(nx, ny, nz);
    ball.velocity = Vec3(vx, vy, vz);
    ball.spinPhase += Vec2(vx, vy).length * dt * 2.5;

    _resolveGoalpostCollisions(ball);

    final outcome = _checkGoalOrBounds(state);
    if (outcome == BoundaryOutcome.none) {
      _checkBallPickup(state);
    }
    return outcome;
  }

  void _resolveGoalpostCollisions(BallState ball) {
    final posts = [
      const Vec2(0.0, PitchConstants.goalMinY),
      const Vec2(0.0, PitchConstants.goalMaxY),
      const Vec2(PitchConstants.length, PitchConstants.goalMinY),
      const Vec2(PitchConstants.length, PitchConstants.goalMaxY),
    ];

    const postRadius = 0.12;
    final minSep = GameConfig.ballRadius + postRadius;

    for (final post in posts) {
      if (ball.position.z > PitchConstants.goalHeight + 0.1) continue;
      final delta = ball.position.xy - post;
      final dist = delta.length;
      if (dist > 1e-5 && dist < minSep) {
        final normal = delta / dist;
        final corrected = post + normal * minSep;
        final v2 = Vec2(ball.velocity.x, ball.velocity.y);
        final dot = v2.dot(normal);
        var reflected = v2;
        if (dot < 0) {
          reflected = (v2 - normal * (2.0 * dot)) * 0.72;
        }
        ball.position = Vec3(corrected.x, corrected.y, ball.position.z);
        ball.velocity = Vec3(reflected.x, reflected.y, ball.velocity.z * 0.8);
      }
    }
  }

  BoundaryOutcome _checkGoalOrBounds(MatchState state) {
    final ball = state.ball;
    final x = ball.position.x;
    final y = ball.position.y;
    final z = ball.position.z;

    final inGoalMouthY =
        y >= PitchConstants.goalMinY && y <= PitchConstants.goalMaxY;
    final underCrossbar = z <= PitchConstants.goalHeight;

    // Away goal at x = length (home team scores)
    if (x >= PitchConstants.length + GameConfig.ballRadius * 0.5) {
      if (inGoalMouthY && underCrossbar) {
        return BoundaryOutcome.homeGoal;
      }
      if (ball.lastTouchSide == MatchSide.away) {
        return BoundaryOutcome.cornerHome;
      }
      // Bounce back into play as quick goal-kick / GK restart
      _restartToGoalkeeper(state, MatchSide.away);
      return BoundaryOutcome.none;
    }

    // Home goal at x = 0 (away team scores)
    if (x <= -GameConfig.ballRadius * 0.5) {
      if (inGoalMouthY && underCrossbar) {
        return BoundaryOutcome.awayGoal;
      }
      if (ball.lastTouchSide == MatchSide.home) {
        return BoundaryOutcome.cornerAway;
      }
      _restartToGoalkeeper(state, MatchSide.home);
      return BoundaryOutcome.none;
    }

    return BoundaryOutcome.none;
  }

  void _restartToGoalkeeper(MatchState state, MatchSide side) {
    final gk = state.players.firstWhere(
      (p) => p.side == side && p.isGoalkeeper,
      orElse: () => state.players.first,
    );
    state.ball.ownerPlayerId = gk.player.id;
    state.ball.lastTouchSide = side;
    state.ball.lastTouchPlayerId = gk.player.id;
    state.ball.position = Vec3(gk.position.x, gk.position.y, 0.0);
    state.ball.velocity = Vec3.zero;
    gk.kickCooldown = 0.45;
  }

  void _checkBallPickup(MatchState state) {
    final ball = state.ball;
    if (ball.ownerPlayerId != null) return;
    if (ball.position.z > 1.35) return;

    MatchPlayerState? bestCandidate;
    var bestDist = double.infinity;

    for (final p in state.players) {
      if (p.kickCooldown > 0.0) continue;
      final d = p.position.distanceTo(ball.position.xy);
      final pickupRange =
          p.isGoalkeeper ? GameConfig.possessionRadius * 1.25 : GameConfig.possessionRadius;
      if (d <= pickupRange && d < bestDist) {
        // Goalkeepers can catch fast shots; outfielders control balls below 18 m/s
        final ballSpeed = Vec2(ball.velocity.x, ball.velocity.y).length;
        if (!p.isGoalkeeper && ballSpeed > 18.0) {
          // Deflection if very fast shot hits an outfielder closely
          if (d < GameConfig.playerRadius + GameConfig.ballRadius) {
            final deflectDir = (ball.position.xy - p.position).normalized();
            ball.velocity = Vec3(
              deflectDir.x * ballSpeed * 0.45,
              deflectDir.y * ballSpeed * 0.45,
              1.6,
            );
            p.kickCooldown = 0.25;
            ball.lastTouchSide = p.side;
            ball.lastTouchPlayerId = p.player.id;
          }
          continue;
        }
        bestDist = d;
        bestCandidate = p;
      }
    }

    if (bestCandidate != null) {
      final wasShotAtGoal = Vec2(ball.velocity.x, ball.velocity.y).length > 10.5;
      if (bestCandidate.isGoalkeeper &&
          wasShotAtGoal &&
          ball.lastTouchSide != null &&
          ball.lastTouchSide != bestCandidate.side) {
        state.events.add(
          MatchEvent(
            minute: state.displayMinute,
            side: bestCandidate.side,
            type: MatchEventType.save,
            playerName: bestCandidate.player.name,
            description: '${bestCandidate.player.name} kritik kurtarış yaptı!',
          ),
        );
      }

      ball.ownerPlayerId = bestCandidate.player.id;
      ball.lastTouchSide = bestCandidate.side;
      ball.lastTouchPlayerId = bestCandidate.player.id;
      ball.velocity = Vec3.zero;
      ball.position = Vec3(bestCandidate.position.x, bestCandidate.position.y, 0.0);
      bestCandidate.kickCooldown = 0.25;

      if (bestCandidate.side == MatchSide.home && !bestCandidate.isGoalkeeper) {
        state.selectedHomePlayerId = bestCandidate.player.id;
      }
    }
  }

  void passBall(
    MatchState state,
    MatchPlayerState passer,
    MatchPlayerState target,
  ) {
    final leadPos = target.position + target.velocity * 0.22;
    final toTarget = leadPos - passer.position;
    final dist = math.max(1.0, toTarget.length);

    final accuracy = (passer.player.passing / 100.0).clamp(0.4, 0.99);
    final maxAngleSpread = (1.0 - accuracy) * 0.18;
    final angleJitter = (_rng.nextDouble() * 2.0 - 1.0) * maxAngleSpread;

    final baseDir = toTarget.normalized();
    final dir = _rotateVec2(baseDir, angleJitter);
    final speed = (9.5 + dist * 0.55).clamp(10.0, 17.5);

    state.ball.ownerPlayerId = null;
    state.ball.lastTouchSide = passer.side;
    state.ball.lastTouchPlayerId = passer.player.id;
    state.ball.position = Vec3(
      passer.position.x + dir.x * 0.65,
      passer.position.y + dir.y * 0.65,
      0.12,
    );
    state.ball.velocity = Vec3(dir.x * speed, dir.y * speed, 1.35);

    passer.facing = dir;
    passer.kickCooldown = 0.35;
  }

  void shootBall(
    MatchState state,
    MatchPlayerState shooter,
    Vec2 targetPoint,
  ) {
    final toGoal = targetPoint - shooter.position;
    final baseDir = toGoal.length > 0.1
        ? toGoal.normalized()
        : (shooter.side == MatchSide.home
            ? const Vec2(1, 0)
            : const Vec2(-1, 0));

    final accuracy = (shooter.player.shooting / 100.0).clamp(0.35, 0.98);
    final spread = (1.0 - accuracy) * 0.24;
    final angleJitter = (_rng.nextDouble() * 2.0 - 1.0) * spread;
    final dir = _rotateVec2(baseDir, angleJitter);

    final powerNorm = (shooter.player.shooting * 0.65 + shooter.player.physical * 0.35) / 100.0;
    final speed = 15.5 + powerNorm * 7.5;
    final loft = 2.0 + _rng.nextDouble() * 2.2;

    state.ball.ownerPlayerId = null;
    state.ball.lastTouchSide = shooter.side;
    state.ball.lastTouchPlayerId = shooter.player.id;
    state.ball.position = Vec3(
      shooter.position.x + dir.x * 0.7,
      shooter.position.y + dir.y * 0.7,
      0.16,
    );
    state.ball.velocity = Vec3(dir.x * speed, dir.y * speed, loft);

    shooter.facing = dir;
    shooter.kickCooldown = 0.45;

    if (shooter.side == MatchSide.home) {
      state.statistics.homeShots += 1;
    } else {
      state.statistics.awayShots += 1;
    }

    // Approximate on-target check for stats
    final goalX = shooter.side == MatchSide.home ? PitchConstants.length : 0.0;
    if (dir.x.abs() > 0.1) {
      final t = (goalX - shooter.position.x) / dir.x;
      if (t > 0) {
        final projectedY = shooter.position.y + dir.y * t;
        if (projectedY >= PitchConstants.goalMinY - 0.3 &&
            projectedY <= PitchConstants.goalMaxY + 0.3) {
          if (shooter.side == MatchSide.home) {
            state.statistics.homeShotsOnTarget += 1;
          } else {
            state.statistics.awayShotsOnTarget += 1;
          }
        }
      }
    }
  }

  bool attemptTackle(
    MatchState state,
    MatchPlayerState tackler,
    MatchPlayerState carrier,
  ) {
    if (tackler.tackleCooldown > 0.0) return false;
    if (tackler.position.distanceTo(carrier.position) > GameConfig.tackleRange) {
      return false;
    }

    tackler.tackleCooldown = GameConfig.tackleCooldownSeconds;
    final tackleScore = tackler.player.defending * 0.65 +
        tackler.player.physical * 0.35 +
        _rng.nextDouble() * 20.0;
    final dribbleScore = carrier.player.dribbling * 0.65 +
        carrier.player.physical * 0.35 +
        _rng.nextDouble() * 18.0;

    if (tackleScore >= dribbleScore) {
      state.ball.ownerPlayerId = tackler.player.id;
      state.ball.lastTouchSide = tackler.side;
      state.ball.lastTouchPlayerId = tackler.player.id;
      state.ball.velocity = Vec3.zero;
      carrier.kickCooldown = 0.65;
      tackler.kickCooldown = 0.22;

      if (tackler.side == MatchSide.home && !tackler.isGoalkeeper) {
        state.selectedHomePlayerId = tackler.player.id;
      }
      return true;
    } else {
      // Failed tackle nudges ball slightly forward
      final push = tackler.facing.normalized() * 0.2;
      carrier.position = _clampPlayerToPitch(carrier.position + push);
      return false;
    }
  }

  Vec2 _rotateVec2(Vec2 v, double radians) {
    final c = math.cos(radians);
    final s = math.sin(radians);
    return Vec2(v.x * c - v.y * s, v.x * s + v.y * c);
  }

  Vec2 _clampPlayerToPitch(Vec2 pos) {
    return Vec2(
      pos.x.clamp(0.45, PitchConstants.length - 0.45),
      pos.y.clamp(0.45, PitchConstants.width - 0.45),
    );
  }
}
