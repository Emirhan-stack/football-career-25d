import 'dart:math' as math;

import '../../core/config/game_config.dart';
import '../../core/constants/pitch_constants.dart';
import '../../core/math/rng.dart';
import '../../core/math/vec2.dart';
import '../../core/math/vec3.dart';
import '../models/match.dart';

enum BoundaryOutcome {
  none,
  homeGoal,
  awayGoal,
  kickInHome,
  kickInAway,
  goalKickHome,
  goalKickAway,
  cornerHome,
  cornerAway,
}

/// Pure Dart 60Hz deterministic physics engine in centered 40m x 20m pitch coords.
class PhysicsEngine {
  final Rng _rng;

  PhysicsEngine(this._rng);

  /// Shared save probability function (Section 3.7 & 5.6) used by both playable GK and simulator.
  static double computeSaveProbability({
    required double gkRating,
    required double shooterAtk,
  }) {
    final goalProb =
        (0.36 + (shooterAtk - gkRating) / 250.0).clamp(0.10, 0.65);
    return (1.0 - goalProb).clamp(0.35, 0.90);
  }

  void stepPlayers(MatchState state, double dt) {
    final ownerId = state.ball.ownerPlayerId;

    for (final p in state.players) {
      p.tackleCooldown = math.max(0.0, p.tackleCooldown - dt);
      p.kickCooldown = math.max(0.0, p.kickCooldown - dt);
      p.stumbleTimer = math.max(0.0, p.stumbleTimer - dt);
      p.poseTimer = math.max(0.0, p.poseTimer - dt);
      p.sprintTimer = math.max(0.0, p.sprintTimer - dt);

      if (p.stumbleTimer > 0.0) {
        p.pose = PlayerActionPose.stumble;
        p.velocity = _applyDeceleration(p.velocity, GameConfig.playerDeceleration * 1.2, dt);
        p.position = _clampPlayerToPitch(p.position + p.velocity * dt);
        continue;
      }

      final hasBall = ownerId == p.player.id;
      final target = p.holdPosition ? null : p.moveTarget;

      // Snappy 5v5 kinematics
      final baseVMax =
          5.0 + ((p.player.speed - 60.0) / 39.0).clamp(0.0, 1.0) * 3.2;
      final fatigueRatio = (p.staminaPoints / 100.0).clamp(0.0, 1.0);
      final fatigueMult = 0.78 + 0.22 * fatigueRatio;
      final dribbleMult = hasBall ? (0.84 + p.player.dribbling / 500.0) : 1.0;
      final sprintBoost = p.sprintTimer > 0.0 ? 1.22 : 1.0;
      final effectiveVMax = baseVMax * fatigueMult * dribbleMult * sprintBoost;

      if (target != null) {
        final toTarget = target - p.position;
        final dist = toTarget.length;
        if (dist > 0.12) {
          final desiredDir = toTarget / dist;
          p.facing = _turnToward(p.facing, desiredDir, GameConfig.playerTurnSpeedRad * 1.25 * dt);
          final arrivalScale = dist < 0.7 ? (0.45 + 0.55 * (dist / 0.7)) : 1.0;
          final desiredVel = desiredDir * (effectiveVMax * arrivalScale);
          p.velocity = _accelerateToward(
            p.velocity,
            desiredVel,
            18.0 * fatigueMult,
            22.0 * fatigueMult,
            dt,
          );
        } else {
          p.moveTarget = null;
          p.isPressingGoal = false;
          p.velocity = _applyDeceleration(p.velocity, GameConfig.playerDeceleration, dt);
        }
      } else {
        p.velocity = _applyDeceleration(p.velocity, GameConfig.playerDeceleration, dt);
      }

      p.position = _clampPlayerToPitch(p.position + p.velocity * dt);

      final speed = p.velocity.length;
      if (speed > 0.25) {
        p.animTime += dt * (1.3 + speed * 0.45);
        // Stamina drain at sprint speed: 100 / (stamina * 1.2) per second, scaled down by effort
        final sprintRatio = (speed / effectiveVMax).clamp(0.0, 1.0);
        if (sprintRatio > 0.7) {
          final drainPerSec = 100.0 / (math.max(40, p.player.stamina) * 1.2);
          p.staminaPoints = (p.staminaPoints - drainPerSec * sprintRatio * 0.25 * dt)
              .clamp(5.0, 100.0);
        }
        if (p.poseTimer <= 0.0) {
          p.pose = PlayerActionPose.run;
        }
      } else {
        p.staminaPoints = (p.staminaPoints + 1.2 * dt).clamp(5.0, 100.0);
        if (p.poseTimer <= 0.0) {
          p.pose = PlayerActionPose.idle;
        }
      }
    }

    _resolvePlayerCollisions(state.players);
  }

  Vec2 _accelerateToward(
    Vec2 current,
    Vec2 desired,
    double accel,
    double decel,
    double dt,
  ) {
    final diff = desired - current;
    final diffLen = diff.length;
    if (diffLen < 1e-5) return desired;
    final rate = desired.length > current.length ? accel : decel;
    final maxDelta = rate * dt;
    if (diffLen <= maxDelta) return desired;
    return current + (diff / diffLen) * maxDelta;
  }

  Vec2 _applyDeceleration(Vec2 current, double decel, double dt) {
    final len = current.length;
    if (len <= 1e-5) return Vec2.zero;
    final drop = decel * dt;
    if (len <= drop) return Vec2.zero;
    return current * ((len - drop) / len);
  }

  Vec2 _turnToward(Vec2 current, Vec2 target, double maxAngle) {
    final curAngle = math.atan2(current.y, current.x);
    final tgtAngle = math.atan2(target.y, target.x);
    var delta = tgtAngle - curAngle;
    while (delta > math.pi) {
      delta -= math.pi * 2.0;
    }
    while (delta < -math.pi) {
      delta += math.pi * 2.0;
    }
    final clamped = delta.clamp(-maxAngle, maxAngle);
    final nextAngle = curAngle + clamped;
    return Vec2(math.cos(nextAngle), math.sin(nextAngle));
  }

  void _resolvePlayerCollisions(List<MatchPlayerState> players) {
    const minDist = GameConfig.playerRadius * 2.0;
    const minDistSq = minDist * minDist;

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

    // Update motion trail
    if (state.tickCount % 2 == 0) {
      final speed = Vec2(ball.velocity.x, ball.velocity.y).length;
      if (ownerId == null && speed > 4.5) {
        ball.trail.add(ball.position);
        if (ball.trail.length > 10) {
          ball.trail.removeAt(0);
        }
      } else if (ball.trail.isNotEmpty) {
        ball.trail.removeAt(0);
      }
    }

    if (ownerId != null) {
      final owner = state.findPlayerById(ownerId);
      if (owner != null) {
        // Section 3.6: gentle arc 0.5m ahead; opens slightly with speed
        final speed = owner.velocity.length;
        final leadDist = 0.45 + (speed / 7.5) * 0.22;
        final dribbleXY = owner.position + owner.facing.normalized() * leadDist;
        ball.position = Vec3(dribbleXY.x, dribbleXY.y, 0.0);
        ball.velocity = Vec3(owner.velocity.x, owner.velocity.y, 0.0);
        ball.spinPhase += speed * dt * 2.6;
        return _checkGoalOrBoundaries(state);
      } else {
        ball.ownerPlayerId = null;
      }
    }

    // Free ball 3D kinematics (Section 3.5)
    var vx = ball.velocity.x;
    var vy = ball.velocity.y;
    var vz = ball.velocity.z;

    if (ball.position.z > 0.005 || vz > 0.01) {
      vz -= GameConfig.gravity * dt;
      final airDrag = math.exp(-0.22 * dt);
      vx *= airDrag;
      vy *= airDrag;
    } else {
      final groundFriction = math.exp(-GameConfig.groundFrictionRate * dt);
      vx *= groundFriction;
      vy *= groundFriction;
      if (vx * vx + vy * vy < 0.01) {
        vx = 0.0;
        vy = 0.0;
      }
    }

    final nx = ball.position.x + vx * dt;
    final ny = ball.position.y + vy * dt;
    var nz = ball.position.z + vz * dt;

    if (nz <= 0.0) {
      nz = 0.0;
      if (vz < -0.9) {
        vz = -vz * GameConfig.bounceRestitution;
      } else {
        vz = 0.0;
      }
    }

    ball.position = Vec3(nx, ny, nz);
    ball.velocity = Vec3(vx, vy, vz);
    ball.spinPhase += Vec2(vx, vy).length * dt * 2.8;

    _resolveGoalpostCollisions(state, ball);

    final outcome = _checkGoalOrBoundaries(state);
    if (outcome == BoundaryOutcome.none) {
      _checkBallPickup(state);
    }
    return outcome;
  }

  void _resolveGoalpostCollisions(MatchState state, BallState ball) {
    const posts = [
      Vec2(PitchConstants.minX, PitchConstants.goalMinY),
      Vec2(PitchConstants.minX, PitchConstants.goalMaxY),
      Vec2(PitchConstants.maxX, PitchConstants.goalMinY),
      Vec2(PitchConstants.maxX, PitchConstants.goalMaxY),
    ];

    const postRadius = 0.08;
    const minSep = GameConfig.ballRadius + postRadius;

    for (final post in posts) {
      if (ball.position.z > PitchConstants.goalHeight + 0.08) continue;
      final delta = ball.position.xy - post;
      final dist = delta.length;
      if (dist > 1e-5 && dist < minSep) {
        final normal = delta / dist;
        final corrected = post + normal * minSep;
        final v2 = Vec2(ball.velocity.x, ball.velocity.y);
        final dot = v2.dot(normal);
        var reflected = v2;
        if (dot < 0) {
          reflected = (v2 - normal * (2.0 * dot)) * GameConfig.postRestitution;
        }
        ball.position = Vec3(corrected.x, corrected.y, ball.position.z);
        ball.velocity = Vec3(reflected.x, reflected.y, ball.velocity.z * 0.7);
        state.postHitCount += 1;
        state.cameraShakeTimer = math.max(state.cameraShakeTimer, 0.22);
      }
    }
  }

  BoundaryOutcome _checkGoalOrBoundaries(MatchState state) {
    if (state.phase != MatchPhase.playing) return BoundaryOutcome.none;

    final ball = state.ball;
    final x = ball.position.x;
    final y = ball.position.y;
    final z = ball.position.z;

    final inGoalMouthY = y >= PitchConstants.goalMinY && y <= PitchConstants.goalMaxY;
    final underCrossbar = z < PitchConstants.goalHeight;

    // Right goal line (x = +20): Home scores
    if (x > PitchConstants.maxX + GameConfig.ballRadius * 0.5) {
      if (inGoalMouthY && underCrossbar) {
        return BoundaryOutcome.homeGoal;
      }
      if (ball.lastTouchSide == MatchSide.away) {
        return BoundaryOutcome.cornerHome;
      }
      return BoundaryOutcome.goalKickAway;
    }

    // Left goal line (x = -20): Away scores
    if (x < PitchConstants.minX - GameConfig.ballRadius * 0.5) {
      if (inGoalMouthY && underCrossbar) {
        return BoundaryOutcome.awayGoal;
      }
      if (ball.lastTouchSide == MatchSide.home) {
        return BoundaryOutcome.cornerAway;
      }
      return BoundaryOutcome.goalKickHome;
    }

    // Sidelines (y = +-10): Kick-in
    if (y > PitchConstants.maxY + GameConfig.ballRadius ||
        y < PitchConstants.minY - GameConfig.ballRadius) {
      return ball.lastTouchSide == MatchSide.home
          ? BoundaryOutcome.kickInAway
          : BoundaryOutcome.kickInHome;
    }

    return BoundaryOutcome.none;
  }

  void _checkBallPickup(MatchState state) {
    final ball = state.ball;
    if (ball.ownerPlayerId != null) return;
    if (ball.position.z > 1.35) return;

    MatchPlayerState? best;
    var bestDist = double.infinity;

    for (final p in state.players) {
      if (p.kickCooldown > 0.0 || p.isStumbling) continue;
      final d = p.position.distanceTo(ball.position.xy);
      final isFriendlyPass = ball.lastTouchSide == p.side;
      final range = p.isGoalkeeper
          ? GameConfig.possessionRange * 1.50
          : (isFriendlyPass ? 0.90 : 0.72);
      if (d <= range && d < bestDist) {
        best = p;
        bestDist = d;
      }
    }

    if (best == null) return;

    final ballSpeed = Vec2(ball.velocity.x, ball.velocity.y).length;
    final isIncomingShot =
        ballSpeed > 10.5 && ball.lastTouchSide != null && ball.lastTouchSide != best.side;

    if (best.isGoalkeeper && isIncomingShot) {
      final shooter = state.findPlayerById(ball.lastTouchPlayerId ?? '');
      final saveProb = computeSaveProbability(
        gkRating: best.player.gkRating,
        shooterAtk: shooter?.player.atkRating ?? 75.0,
      );
      if (_rng.nextDouble() > saveProb) {
        // Ball slips past GK dive!
        best.pose = PlayerActionPose.dive;
        best.poseTimer = 0.45;
        best.kickCooldown = 0.45;
        return;
      }

      // Saved!
      best.pose = PlayerActionPose.dive;
      best.poseTimer = 0.42;
      if (best.side == MatchSide.home) {
        state.statistics.homeSaves += 1;
      } else {
        state.statistics.awaySaves += 1;
      }
      state.events.add(
        MatchEvent(
          minute: math.max(1, state.displayMinute),
          side: best.side,
          type: MatchEventType.save,
          playerName: best.player.name,
          description: '${math.max(1, state.displayMinute)}\' — ${best.player.name} kurtardı!',
        ),
      );

      // Parry hard shots laterally ~55% of the time for rebound chances
      if (ballSpeed > 15.0 && _rng.nextDouble() < 0.55) {
        final outDirX = best.side == MatchSide.home ? 1.0 : -1.0;
        final sideDirY = best.position.y >= 0 ? 1.0 : -1.0;
        ball.velocity = Vec3(
          outDirX * _rng.range(3.5, 5.5),
          sideDirY * _rng.range(3.5, 6.2),
          1.4,
        );
        ball.lastTouchSide = best.side;
        ball.lastTouchPlayerId = best.player.id;
        best.kickCooldown = 0.45;
        return;
      }
      best.gkHoldTimer = 1.3;
    } else if (!best.isGoalkeeper &&
        ball.lastTouchSide != best.side &&
        ballSpeed > GameConfig.maxControlBallSpeed) {
      // Too fast to trap cleanly -> deflection
      final deflectDir = (ball.position.xy - best.position).normalized();
      ball.velocity = Vec3(
        deflectDir.x * ballSpeed * 0.42,
        deflectDir.y * ballSpeed * 0.42,
        1.4,
      );
      ball.lastTouchSide = best.side;
      ball.lastTouchPlayerId = best.player.id;
      best.kickCooldown = 0.22;
      return;
    }

    ball.ownerPlayerId = best.player.id;
    ball.lastTouchSide = best.side;
    ball.lastTouchPlayerId = best.player.id;
    ball.velocity = Vec3.zero;
    ball.position = Vec3(best.position.x, best.position.y, 0.0);
    best.kickCooldown = 0.20;
    if (best.isGoalkeeper && !isIncomingShot) {
      best.gkHoldTimer = 1.5;
    }

    // Section 4.4: Auto-select teammate receiving ball (unless locked)
    if (best.side == MatchSide.home &&
        !best.isGoalkeeper &&
        state.selectionLockTimer <= 0.0) {
      state.selectedHomePlayerId = best.player.id;
    }
  }

  /// Section 3.5 & 4.3: Pass speed 9-16 m/s with passing-based Gaussian angle accuracy.
  void passBallToPoint(
    MatchState state,
    MatchPlayerState passer,
    Vec2 targetPoint, {
    bool isLob = false,
  }) {
    final toTarget = targetPoint - passer.position;
    final dist = math.max(0.8, toTarget.length);
    final baseDir = toTarget / dist;

    final sigmaDeg = (100.0 - passer.player.passing) * 0.18;
    final angleRad = _rng.nextGaussian() * (sigmaDeg * math.pi / 180.0);
    final dir = _rotateVec2(baseDir, angleRad);

    final speed = (9.0 + dist * 0.36).clamp(9.0, 16.0);
    final vz = isLob ? (2.6 + dist * 0.08).clamp(2.4, 4.5) : 1.05;

    state.ball.ownerPlayerId = null;
    state.ball.lastTouchSide = passer.side;
    state.ball.lastTouchPlayerId = passer.player.id;
    state.ball.position = Vec3(
      passer.position.x + dir.x * 0.52,
      passer.position.y + dir.y * 0.52,
      0.12,
    );
    state.ball.velocity = Vec3(dir.x * speed, dir.y * speed, vz);

    passer.facing = dir;
    passer.pose = PlayerActionPose.kick;
    passer.poseTimer = 0.25;
    passer.kickCooldown = 0.32;
    passer.holdPosition = false;

    if (passer.side == MatchSide.home) {
      state.statistics.homePasses += 1;
    } else {
      state.statistics.awayPasses += 1;
    }

    state.events.add(
      MatchEvent(
        minute: math.max(1, state.displayMinute),
        side: passer.side,
        type: MatchEventType.pass,
        playerName: passer.player.name,
        description: '${passer.player.name} pas verdi',
      ),
    );
  }

  void passBall(
    MatchState state,
    MatchPlayerState passer,
    MatchPlayerState target,
  ) {
    final leadPos = target.position + target.velocity * 0.20;
    // Check if an opponent blocks direct lane -> slight lobbed curve
    var blocked = false;
    final toTarget = leadPos - passer.position;
    final len = toTarget.length;
    if (len > 1.5) {
      final dir = toTarget / len;
      for (final opp in state.players) {
        if (opp.side == passer.side) continue;
        final proj = (opp.position - passer.position).dot(dir);
        if (proj > 0.6 && proj < len - 0.6) {
          final perp = (opp.position - (passer.position + dir * proj)).length;
          if (perp < 1.05) {
            blocked = true;
            break;
          }
        }
      }
    }
    passBallToPoint(state, passer, leadPos, isLob: blocked);
  }

  /// Section 3.5 & 4.3: Shot speed 14-26 m/s with sigma = (100 - shooting) * 0.35 deg.
  void shootBall(
    MatchState state,
    MatchPlayerState shooter,
    Vec2 targetPoint, {
    double powerFactor = 0.82,
  }) {
    final toGoal = targetPoint - shooter.position;
    final dist = math.max(1.0, toGoal.length);
    final baseDir = toGoal / dist;

    final sigmaDeg = (100.0 - shooter.player.shooting) * 0.35;
    final angleRad = _rng.nextGaussian() * (sigmaDeg * math.pi / 180.0);
    final dir = _rotateVec2(baseDir, angleRad);

    final quality = (shooter.player.shooting * 0.70 + shooter.player.physical * 0.30) / 100.0;
    final clampedPower = powerFactor.clamp(0.40, 1.0);
    final speed = (14.0 + quality * 9.5 * clampedPower + (1.0 - (dist / 35.0).clamp(0.0, 1.0)) * 2.5)
        .clamp(14.0, 26.0);
    final vz = 1.4 + clampedPower * 1.6 + _rng.range(0.0, 0.8);

    state.ball.ownerPlayerId = null;
    state.ball.lastTouchSide = shooter.side;
    state.ball.lastTouchPlayerId = shooter.player.id;
    state.ball.position = Vec3(
      shooter.position.x + dir.x * 0.55,
      shooter.position.y + dir.y * 0.55,
      0.14,
    );
    state.ball.velocity = Vec3(dir.x * speed, dir.y * speed, vz);

    shooter.facing = dir;
    shooter.pose = PlayerActionPose.kick;
    shooter.poseTimer = 0.30;
    shooter.kickCooldown = 0.42;
    shooter.holdPosition = false;
    state.cameraZoomPulseTimer = 0.40;

    if (shooter.side == MatchSide.home) {
      state.statistics.homeShots += 1;
    } else {
      state.statistics.awayShots += 1;
    }

    final goalX = shooter.side == MatchSide.home ? PitchConstants.maxX : PitchConstants.minX;
    var onTarget = false;
    if (dir.x.abs() > 0.08) {
      final t = (goalX - shooter.position.x) / dir.x;
      if (t > 0) {
        final projY = shooter.position.y + dir.y * t;
        if (projY >= PitchConstants.goalMinY - 0.15 &&
            projY <= PitchConstants.goalMaxY + 0.15) {
          onTarget = true;
        }
      }
    }

    if (onTarget) {
      if (shooter.side == MatchSide.home) {
        state.statistics.homeShotsOnTarget += 1;
      } else {
        state.statistics.awayShotsOnTarget += 1;
      }
    }

    state.events.add(
      MatchEvent(
        minute: math.max(1, state.displayMinute),
        side: shooter.side,
        type: MatchEventType.shot,
        playerName: shooter.player.name,
        description: '${shooter.player.name} şut çekti!',
      ),
    );
  }

  /// Section 3.6 exact tackle probability + 0.6s stumble penalty on failure.
  bool attemptTackle(
    MatchState state,
    MatchPlayerState tackler,
    MatchPlayerState carrier,
  ) {
    if (tackler.tackleCooldown > 0.0 || tackler.isStumbling) return false;
    final dist = tackler.position.distanceTo(carrier.position);
    if (dist > 1.35) {
      return false;
    }

    // Active forward tackle lunge
    if (dist > 0.1) {
      final lungeDir = (carrier.position - tackler.position) / dist;
      tackler.facing = lungeDir;
      tackler.velocity = tackler.velocity + lungeDir * 3.2;
    }

    tackler.tackleCooldown = GameConfig.tackleCooldownSeconds;
    tackler.pose = PlayerActionPose.tackle;
    tackler.poseTimer = 0.34;

    // Check if tackling from behind
    final toTackler = (tackler.position - carrier.position).normalized();
    final isFromBehind = carrier.facing.dot(toTackler) < -0.25 ? 1.0 : 0.0;

    final pWin = (0.45 +
            (tackler.player.defending - carrier.player.dribbling) / 200.0 +
            0.10 * (tackler.player.physical - carrier.player.physical) / 100.0 -
            0.15 * isFromBehind)
        .clamp(0.10, 0.85);

    if (tackler.side == MatchSide.home) {
      state.statistics.homeTackles += 1;
    } else {
      state.statistics.awayTackles += 1;
    }

    if (_rng.nextDouble() < pWin) {
      state.ball.ownerPlayerId = tackler.player.id;
      state.ball.lastTouchSide = tackler.side;
      state.ball.lastTouchPlayerId = tackler.player.id;
      state.ball.velocity = Vec3.zero;
      carrier.kickCooldown = 0.65;
      tackler.kickCooldown = 0.18;

      if (tackler.side == MatchSide.home && !tackler.isGoalkeeper) {
        state.selectedHomePlayerId = tackler.player.id;
      }

      state.events.add(
        MatchEvent(
          minute: math.max(1, state.displayMinute),
          side: tackler.side,
          type: MatchEventType.tackle,
          playerName: tackler.player.name,
          description: '${tackler.player.name} topu kaptı!',
        ),
      );
      return true;
    } else {
      tackler.stumbleTimer = GameConfig.failedTackleStumbleSeconds;
      tackler.moveTarget = null;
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
      pos.x.clamp(PitchConstants.minX + 0.4, PitchConstants.maxX - 0.4),
      pos.y.clamp(PitchConstants.minY + 0.4, PitchConstants.maxY - 0.4),
    );
  }
}
