import { Exercise, Workout, WorkoutExerciseRef, WorkoutLog, WorkoutLogExercise, WorkoutSetDef } from '../types';

/**
 * Normalizes workout exercises for structural comparison (order, exercises, sets, types, reps, minReps, targetReps).
 * Changes to plan name, assigned users, or category do not affect this snapshot.
 */
export function normalizeExercisesForComparison(exercises: WorkoutExerciseRef[]): string {
  const normalized = (exercises || []).map((ex) => ({
    exerciseId: ex.exerciseId,
    sets: (ex.sets || []).map((s) => ({
      type: s.type,
      reps: Number(s.reps) || 0,
      minReps: s.type === 'regular' ? Number(s.minReps) || 0 : 0,
      targetReps: s.type === 'regular' ? Number(s.targetReps) || 0 : 0,
    })),
  }));
  return JSON.stringify(normalized);
}

/**
 * Calculate 1-Rep Max using the Brzycki formula.
 */
export function calculate1RepMax(weight: number, reps: number): number {
  if (reps <= 1) return weight;
  const factor = Math.max(0.05, 1.0278 - 0.0278 * reps);
  return Math.round(weight / factor);
}

/**
 * Calculate actual moved weight for an exercise taking bodyweight flags into account.
 */
export function getDisplayWeightForExercise(
  exercise: Pick<Exercise, 'bodyweightMoved' | 'bodyweightPartiallyMoved'>,
  enteredWeight: number,
  bodyweight: number
): number {
  if (exercise.bodyweightMoved) {
    return enteredWeight + bodyweight;
  }
  if (exercise.bodyweightPartiallyMoved) {
    return Math.max(0, bodyweight - enteredWeight);
  }
  return enteredWeight;
}

/**
 * Inverse Brzycki formula: given a target 1-Rep Max and target reps,
 * returns the entered weight (rounded down so moved weight stays at or just below the 1RM target).
 */
export function calculateWeightForTarget1RM(
  target1RM: number,
  targetReps: number,
  exercise: Pick<Exercise, 'bodyweightMoved' | 'bodyweightPartiallyMoved'>,
  bodyweight: number
): number {
  if (target1RM <= 0) return 0;

  const factor = targetReps <= 1 ? 1 : Math.max(0.05, 1.0278 - 0.0278 * targetReps);
  const targetDisplayWeight = target1RM * factor;

  if (exercise.bodyweightMoved) {
    return Math.max(0, Math.floor(targetDisplayWeight - bodyweight));
  }
  if (exercise.bodyweightPartiallyMoved) {
    // Assistance weight reduces bodyweight: ceil keeps moved weight (bodyweight - entered) <= targetDisplayWeight
    return Math.max(0, Math.ceil(bodyweight - targetDisplayWeight));
  }
  return Math.max(0, Math.floor(targetDisplayWeight));
}

/**
 * Sorts logs newest-first, using ISO completedAt when available and falling back to YYYY-MM-DD date.
 */
export function sortWorkoutLogsNewestFirst(logs: WorkoutLog[]): WorkoutLog[] {
  return [...logs].sort((a, b) => {
    const aKey = a.completedAt || a.date || '';
    const bKey = b.completedAt || b.date || '';
    return bKey.localeCompare(aKey);
  });
}

/**
 * Checks whether the training plan structure has been updated more recently than the given workout log.
 */
export function isPlanUpdatedSinceLog(workout: Pick<Workout, 'updatedAt'>, lastLog?: WorkoutLog): boolean {
  if (!workout.updatedAt) return false;
  if (!lastLog) return true;

  if (lastLog.completedAt) {
    return workout.updatedAt > lastLog.completedAt;
  }

  // Legacy logs only store YYYY-MM-DD (UTC). Any plan update on or after that day is treated as newer
  // than a legacy log that predates completedAt timestamps.
  const updatedDate = workout.updatedAt.slice(0, 10);
  return updatedDate >= lastLog.date;
}

/**
 * Computes the highest 1-Rep Max achieved in a logged exercise across its regular sets.
 */
export function getMax1RMFromLoggedExercise(
  loggedEx: WorkoutLogExercise | undefined,
  exercise: Exercise,
  bodyweight: number
): number {
  if (!loggedEx?.sets?.length) return 0;
  const regularSets = loggedEx.sets.filter((s) => s.type === 'regular' || !s.type);
  if (regularSets.length === 0) return 0;

  let max1RM = 0;
  for (const s of regularSets) {
    const displayWeight = getDisplayWeightForExercise(exercise, s.weight, bodyweight);
    const set1RM = calculate1RepMax(displayWeight, s.reps);
    if (set1RM > max1RM) {
      max1RM = set1RM;
    }
  }
  return max1RM;
}

/**
 * Finds the most recent log for a specific exercise, preferring logs from the exact workout plan
 * and optionally falling back to any workout plan.
 */
export function findLastLogForExercise(
  sortedLogsNewestFirst: WorkoutLog[],
  exerciseId: string,
  workoutId?: string,
  requirePositive1RM?: { exercise: Exercise; bodyweight: number }
): WorkoutLog | undefined {
  const matches = (log: WorkoutLog) => {
    const ex = log.exercises?.find((e) => e.exerciseId === exerciseId);
    if (!ex) return false;
    if (requirePositive1RM) {
      return getMax1RMFromLoggedExercise(ex, requirePositive1RM.exercise, requirePositive1RM.bodyweight) > 0;
    }
    return true;
  };

  if (workoutId) {
    return sortedLogsNewestFirst.find((log) => log.workoutId === workoutId && matches(log));
  }
  return sortedLogsNewestFirst.find(matches);
}

/**
 * Finds the last known warmup set weight for an exercise (preferring this plan, then any plan; fallback 0 kg).
 */
export function findLastWarmupWeight(
  sortedLogsNewestFirst: WorkoutLog[],
  exerciseId: string,
  workoutId: string,
  warmupIdx: number
): number {
  const getWarmupWeightFromLog = (log: WorkoutLog): number | null => {
    const ex = log.exercises?.find((e) => e.exerciseId === exerciseId);
    if (!ex?.sets?.length) return null;
    const warmupSets = ex.sets.filter((s) => s.type === 'warmup');
    if (warmupSets.length === 0) return null;
    const matched = warmupSets[warmupIdx] || warmupSets[warmupSets.length - 1];
    return typeof matched.weight === 'number' ? matched.weight : null;
  };

  for (const log of sortedLogsNewestFirst) {
    if (log.workoutId !== workoutId) continue;
    const w = getWarmupWeightFromLog(log);
    if (w !== null) return w;
  }

  for (const log of sortedLogsNewestFirst) {
    const w = getWarmupWeightFromLog(log);
    if (w !== null) return w;
  }

  return 0;
}

export interface InitializedSetValues {
  type: 'warmup' | 'regular';
  weight: number;
  reps: number;
  repsRight: number;
}

/**
 * Computes initial weight & reps for each set of an exercise when starting a workout session:
 * - Warmup sets ALWAYS take reps from the training plan (`s.reps || 10`).
 *   Weight comes from matching warmup set in this plan's last session (if plan not updated),
 *   otherwise last known warmup weight (preferring this plan, fallback 0 kg).
 * - Regular sets:
 *   - If plan was NOT updated since the last log of this exercise in THIS plan, copy weight & reps
 *     from the matching regular set of that plan's last log.
 *   - If plan WAS updated (or no regular sets logged in this plan yet), use the plan's Max reps
 *     (`s.targetReps || s.reps || 8`) and calculate weight from the last 1RM (preferring this plan,
 *     falling back to any plan), rounded down to a whole integer (or default 25 kg if no 1RM exists).
 */
export function computeInitialSetsForExercise(
  workout: Workout,
  exercise: Exercise,
  setDefs: WorkoutSetDef[],
  sortedLogsNewestFirst: WorkoutLog[],
  bodyweight: number
): InitializedSetValues[] {
  const lastPlanLog = findLastLogForExercise(sortedLogsNewestFirst, exercise.id, workout.id);
  const planUpdated = isPlanUpdatedSinceLog(workout, lastPlanLog);
  const lastPlanEx = lastPlanLog?.exercises?.find((e) => e.exerciseId === exercise.id);
  const prevPlanRegularSets = lastPlanEx ? lastPlanEx.sets.filter((s) => s.type === 'regular' || !s.type) : [];
  const prevPlanWarmupSets = lastPlanEx ? lastPlanEx.sets.filter((s) => s.type === 'warmup') : [];

  // Last 1RM for this exercise: prefer this training plan, fall back to any plan
  const last1RMPlanLog = findLastLogForExercise(sortedLogsNewestFirst, exercise.id, workout.id, {
    exercise,
    bodyweight,
  });
  const last1RMAnyLog =
    last1RMPlanLog ||
    findLastLogForExercise(sortedLogsNewestFirst, exercise.id, undefined, {
      exercise,
      bodyweight,
    });
  const last1RM = last1RMAnyLog
    ? getMax1RMFromLoggedExercise(
        last1RMAnyLog.exercises.find((e) => e.exerciseId === exercise.id),
        exercise,
        bodyweight
      )
    : 0;

  let warmupCounter = 0;
  let regularCounter = 0;

  return setDefs.map((s) => {
    if (s.type === 'warmup') {
      const warmupIdx = warmupCounter++;
      const reps = s.reps || 10;
      let weight = 0;

      if (!planUpdated && prevPlanWarmupSets.length > 0) {
        const prevWarmup = prevPlanWarmupSets[warmupIdx] || prevPlanWarmupSets[prevPlanWarmupSets.length - 1];
        weight = prevWarmup.weight;
      } else {
        weight = findLastWarmupWeight(sortedLogsNewestFirst, exercise.id, workout.id, warmupIdx);
      }

      return {
        type: 'warmup',
        weight,
        reps,
        repsRight: reps,
      };
    }

    // Regular set
    const regularIdx = regularCounter++;
    const planMaxReps = s.targetReps || s.reps || 8;

    if (!planUpdated && prevPlanRegularSets.length > 0) {
      const prevSet = prevPlanRegularSets[regularIdx] || prevPlanRegularSets[prevPlanRegularSets.length - 1];
      const reps = typeof prevSet.reps === 'number' ? prevSet.reps : planMaxReps;
      const repsRight = typeof prevSet.repsRight === 'number' ? prevSet.repsRight : reps;
      return {
        type: 'regular',
        weight: prevSet.weight,
        reps,
        repsRight,
      };
    }

    const weight =
      last1RM > 0 ? calculateWeightForTarget1RM(last1RM, planMaxReps, exercise, bodyweight) : 25;

    return {
      type: 'regular',
      weight,
      reps: planMaxReps,
      repsRight: planMaxReps,
    };
  });
}
