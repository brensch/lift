// GENERATED FROM app/copy.yaml BY scripts/gen_copy.py — DO NOT EDIT.
// Edit the YAML, then run `make copy`.
// ignore_for_file: type=lint

class Copy {
  final CopyLaunch launch;
  final CopyTutorial tutorial;
  final CopyWorkoutTutorial workoutTutorial;
  final CopyLibrary library;
  final CopyRotation rotation;
  final CopyLogin login;
  final CopyPermissions permissions;
  final CopyOnboarding onboarding;
  final List<CopyTapFeelsItem> tapFeels;
  final List<CopySoundsItem> sounds;
  final CopyLostPasskey lostPasskey;
  final CopyPasskeyErrors passkeyErrors;
  final CopyErrors errors;
  final CopyLogs logs;
  final CopyBuildInfo buildInfo;
  final CopyHeartZones heartZones;
  final CopyRecoveryAlert recoveryAlert;
  final CopyNewPasskeyAlert newPasskeyAlert;
  final CopyWorkout workout;
  final CopyPlan plan;
  final CopyExercise exercise;
  final CopyYourData yourData;
  final CopySortLifts sortLifts;
  final CopySaveWorkout saveWorkout;
  final CopyMatchProgram matchProgram;
  final CopyExercisePicker exercisePicker;
  final CopyHeartRate heartRate;
  final CopyJoinRequest joinRequest;
  final CopyPush push;
  final CopyMultiplayer multiplayer;
  final CopyGymBro gymBro;
  final CopyAchievements achievements;
  final CopyMotivate motivate;
  final CopyLeaderboard leaderboard;
  final CopyMenu menu;
  final CopyFoods foods;
  final CopyReportBug reportBug;
  final CopySetLog setLog;
  final CopyWorkoutNotes workoutNotes;
  final CopyClockPage clockPage;
  final CopyPlates plates;
  final CopyAdjustWeight adjustWeight;
  final CopySetForm setForm;
  final CopyLiveEdit liveEdit;
  final CopySetEdit setEdit;
  final CopyRestNow restNow;
  final CopyWeightPicker weightPicker;
  final CopyTemplateUpdate templateUpdate;
  final CopyParticipant participant;
  final CopyFollow follow;
  final CopyHealth health;
  final CopyChangelog changelog;
  final CopyNotifications notifications;
  final CopyTimerNotification timerNotification;
  final CopyRestNotification restNotification;
  final CopyInvite invite;
  final String sessionExpired;
  final CopyUpdateRequired updateRequired;
  final CopyErrorDialog errorDialog;
  final CopyTemplateEditor templateEditor;
  final CopyHistory history;
  final CopyLifts lifts;
  final CopyAgo ago;
  final CopyBody body;
  final CopyBodyRecord bodyRecord;
  final CopyHome home;
  final CopyWorkoutPage workoutPage;
  final CopyStartup startup;
  final CopyHuged huged;
  final CopyShare share;
  final CopySummary summary;
  final CopySettings settings;
  final CopyProgram program;
  final CopyProfileMarker profileMarker;
  final CopyPasskeys passkeys;
  final CopyAddPasskey addPasskey;
  final CopyPlateColours plateColours;
  final CopyLearn learn;
  final CopyMaths maths;
  final CopyMotivation motivation;
  final CopyQuotes quotes;
  final CopyWorkoutStatus workoutStatus;
  final CopyAppIcon appIcon;
  final CopyExerciseLog exerciseLog;
  final CopyLiftInfo liftInfo;
  final CopyChanges changes;
  final CopyConnectAi connectAi;
  final CopyRules rules;
  final CopyPhases phases;
  final CopyUnsaved unsaved;
  final CopyWorkouts workouts;
  final CopyMuscles muscles;
  final CopyExerciseEditor exerciseEditor;
  final CopyMuscleTicks muscleTicks;
  final CopyMuscleGroups muscleGroups;
  final CopyMusclePage musclePage;
  final CopyCredits credits;
  final CopyAppImport appImport;
  final CopyNext next;
  const Copy({
    required this.launch,
    required this.tutorial,
    required this.workoutTutorial,
    required this.library,
    required this.rotation,
    required this.login,
    required this.permissions,
    required this.onboarding,
    required this.tapFeels,
    required this.sounds,
    required this.lostPasskey,
    required this.passkeyErrors,
    required this.errors,
    required this.logs,
    required this.buildInfo,
    required this.heartZones,
    required this.recoveryAlert,
    required this.newPasskeyAlert,
    required this.workout,
    required this.plan,
    required this.exercise,
    required this.yourData,
    required this.sortLifts,
    required this.saveWorkout,
    required this.matchProgram,
    required this.exercisePicker,
    required this.heartRate,
    required this.joinRequest,
    required this.push,
    required this.multiplayer,
    required this.gymBro,
    required this.achievements,
    required this.motivate,
    required this.leaderboard,
    required this.menu,
    required this.foods,
    required this.reportBug,
    required this.setLog,
    required this.workoutNotes,
    required this.clockPage,
    required this.plates,
    required this.adjustWeight,
    required this.setForm,
    required this.liveEdit,
    required this.setEdit,
    required this.restNow,
    required this.weightPicker,
    required this.templateUpdate,
    required this.participant,
    required this.follow,
    required this.health,
    required this.changelog,
    required this.notifications,
    required this.timerNotification,
    required this.restNotification,
    required this.invite,
    required this.sessionExpired,
    required this.updateRequired,
    required this.errorDialog,
    required this.templateEditor,
    required this.history,
    required this.lifts,
    required this.ago,
    required this.body,
    required this.bodyRecord,
    required this.home,
    required this.workoutPage,
    required this.startup,
    required this.huged,
    required this.share,
    required this.summary,
    required this.settings,
    required this.program,
    required this.profileMarker,
    required this.passkeys,
    required this.addPasskey,
    required this.plateColours,
    required this.learn,
    required this.maths,
    required this.motivation,
    required this.quotes,
    required this.workoutStatus,
    required this.appIcon,
    required this.exerciseLog,
    required this.liftInfo,
    required this.changes,
    required this.connectAi,
    required this.rules,
    required this.phases,
    required this.unsaved,
    required this.workouts,
    required this.muscles,
    required this.exerciseEditor,
    required this.muscleTicks,
    required this.muscleGroups,
    required this.musclePage,
    required this.credits,
    required this.appImport,
    required this.next,
  });
}

class CopyNext {
  final String scheduleTitle;
  final CopyNextWhy why;
  final CopyNextLift lift;
  final String previousMonth;
  final String nextMonth;
  final List<String> months;
  final String done;
  final String planned;
  final String nothingOnDay;
  final String bodyLoad;
  final String editMuscles;
  final CopyNextLegend legend;
  final String dueNow;
  final String tomorrow;
  final String nothing;
  final List<String> daysShort;
  final String reminderTitle;
  final String reminderBody;
  const CopyNext({
    required this.scheduleTitle,
    required this.why,
    required this.lift,
    required this.previousMonth,
    required this.nextMonth,
    required this.months,
    required this.done,
    required this.planned,
    required this.nothingOnDay,
    required this.bodyLoad,
    required this.editMuscles,
    required this.legend,
    required this.dueNow,
    required this.tomorrow,
    required this.nothing,
    required this.daysShort,
    required this.reminderTitle,
    required this.reminderBody,
  });
}

class CopyNextLegend {
  final String none;
  final String target;
  final String recovering;
  const CopyNextLegend({
    required this.none,
    required this.target,
    required this.recovering,
  });
}

class CopyNextLift {
  final String history;
  const CopyNextLift({required this.history});
}

class CopyNextWhy {
  final String whenHeading;
  final String dueByVolume;
  final String dueInOrder;
  final String dueByDay;
  final String pickedHeading;
  final String behindHeading;
  final String recoveringHeading;
  final String setsOfTarget;
  final String hoursLeft;
  final CopyNextWhyKinds kinds;
  const CopyNextWhy({
    required this.whenHeading,
    required this.dueByVolume,
    required this.dueInOrder,
    required this.dueByDay,
    required this.pickedHeading,
    required this.behindHeading,
    required this.recoveringHeading,
    required this.setsOfTarget,
    required this.hoursLeft,
    required this.kinds,
  });
}

class CopyNextWhyKinds {
  final String estimatedMax;
  final String linear;
  final String double;
  final String fixed;
  final String cycle;
  final String percentOfMax;
  final String formula;
  const CopyNextWhyKinds({
    required this.estimatedMax,
    required this.linear,
    required this.double,
    required this.fixed,
    required this.cycle,
    required this.percentOfMax,
    required this.formula,
  });
}

class CopyAppImport {
  final String title;
  final String reading;
  final String summary;
  final String already;
  final String nothingNew;
  final String unitHeading;
  final String unitTitle;
  final String unitLb;
  final String unitKg;
  final String unitStated;
  final String unitHeaviest;
  final String exercisesHeading;
  final String exercisesHint;
  final String exerciseSub;
  final String asLift;
  final String asNew;
  final String leftOut;
  final String chooseNew;
  final String chooseSkip;
  final String chooseOther;
  final String pickLift;
  final String noAchievements;
  final String problemsHeading;
  final String import;
  final String importing;
  final String done;
  final String failed;
  final String notText;
  const CopyAppImport({
    required this.title,
    required this.reading,
    required this.summary,
    required this.already,
    required this.nothingNew,
    required this.unitHeading,
    required this.unitTitle,
    required this.unitLb,
    required this.unitKg,
    required this.unitStated,
    required this.unitHeaviest,
    required this.exercisesHeading,
    required this.exercisesHint,
    required this.exerciseSub,
    required this.asLift,
    required this.asNew,
    required this.leftOut,
    required this.chooseNew,
    required this.chooseSkip,
    required this.chooseOther,
    required this.pickLift,
    required this.noAchievements,
    required this.problemsHeading,
    required this.import,
    required this.importing,
    required this.done,
    required this.failed,
    required this.notText,
  });
}

class CopyCredits {
  final String title;
  final String rowSub;
  final String figure;
  final String figureBy;
  final String figureChanged;
  const CopyCredits({
    required this.title,
    required this.rowSub,
    required this.figure,
    required this.figureBy,
    required this.figureChanged,
  });
}

class CopyMusclePage {
  final String title;
  final String edit;
  final String worked;
  final String recovering;
  final String noGroups;
  final String rested;
  final String figure;
  final String legendNone;
  final String legendFull;
  final String legendRested;
  final String legendTrained;
  const CopyMusclePage({
    required this.title,
    required this.edit,
    required this.worked,
    required this.recovering,
    required this.noGroups,
    required this.rested,
    required this.figure,
    required this.legendNone,
    required this.legendFull,
    required this.legendRested,
    required this.legendTrained,
  });
}

class CopyMuscleGroups {
  final String title;
  final String hint;
  final String onHome;
  final String offHome;
  final String dropHere;
  final String groupSub;
  final String groupSubOne;
  final String offSub;
  final String offSubOne;
  final String add;
  final String newTitle;
  final String members;
  final String membersTitle;
  final String membersHint;
  final String membersNeeded;
  final String onHomeDetail;
  final String targetLow;
  final String targetHigh;
  final String targetNote;
  final String standard;
  final String reset;
  final String resetTitle;
  final String resetBody;
  final String resetConfirm;
  final String remove;
  final String removeTitle;
  final String removeBody;
  final String removeConfirm;
  final String cancel;
  final String nameTaken;
  final String failed;
  final String removedElsewhere;
  final String ofTarget;
  final String recovering;
  final String each;
  final String how;
  final String howOne;
  final String from;
  final String fromSets;
  final String fromSetsOne;
  final String nothing;
  final String allDeep;
  final String edit;
  const CopyMuscleGroups({
    required this.title,
    required this.hint,
    required this.onHome,
    required this.offHome,
    required this.dropHere,
    required this.groupSub,
    required this.groupSubOne,
    required this.offSub,
    required this.offSubOne,
    required this.add,
    required this.newTitle,
    required this.members,
    required this.membersTitle,
    required this.membersHint,
    required this.membersNeeded,
    required this.onHomeDetail,
    required this.targetLow,
    required this.targetHigh,
    required this.targetNote,
    required this.standard,
    required this.reset,
    required this.resetTitle,
    required this.resetBody,
    required this.resetConfirm,
    required this.remove,
    required this.removeTitle,
    required this.removeBody,
    required this.removeConfirm,
    required this.cancel,
    required this.nameTaken,
    required this.failed,
    required this.removedElsewhere,
    required this.ofTarget,
    required this.recovering,
    required this.each,
    required this.how,
    required this.howOne,
    required this.from,
    required this.fromSets,
    required this.fromSetsOne,
    required this.nothing,
    required this.allDeep,
    required this.edit,
  });
}

class CopyMuscleTicks {
  final CopyMuscleTicksAmounts amounts;
  final CopyMuscleTicksAmountsSub amountsSub;
  final String worked;
  final String mixed;
  final String other;
  final String deep;
  final String open;
  final String close;
  const CopyMuscleTicks({
    required this.amounts,
    required this.amountsSub,
    required this.worked,
    required this.mixed,
    required this.other,
    required this.deep,
    required this.open,
    required this.close,
  });
}

class CopyMuscleTicksAmountsSub {
  final String main;
  final String helps;
  final String bit;
  const CopyMuscleTicksAmountsSub({
    required this.main,
    required this.helps,
    required this.bit,
  });
}

class CopyMuscleTicksAmounts {
  final String main;
  final String helps;
  final String bit;
  final String none;
  const CopyMuscleTicksAmounts({
    required this.main,
    required this.helps,
    required this.bit,
    required this.none,
  });
}

class CopyExerciseEditor {
  final String newTitle;
  final String editTitle;
  final String newButton;
  final String editButton;
  final String name;
  final String shortName;
  final String description;
  final String form;
  final String equipment;
  final CopyExerciseEditorEquipmentNames equipmentNames;
  final String measure;
  final CopyExerciseEditorMeasureNames measureNames;
  final String perSide;
  final String perSideDetail;
  final String oneDumbbell;
  final String likeHeading;
  final String muscles;
  final String musclesHeading;
  final String musclesHint;
  final String addMuscle;
  final String removeMuscle;
  final String musclesNeeded;
  final String nameNeeded;
  final String whatItIs;
  final String howTo;
  final String worksHeading;
  final String worksHint;
  final String worksPast;
  final String tickOne;
  final String musclesPrompt;
  final String optional;
  final String bothNeeded;
  final String tickMore;
  final String nameTaken;
  final String exists;
  final String existsUse;
  final String schlifts;
  final String remove;
  final String removeTitle;
  final String removeBody;
  final String removeConfirm;
  final String cancel;
  final String hasHistory;
  final String failed;
  const CopyExerciseEditor({
    required this.newTitle,
    required this.editTitle,
    required this.newButton,
    required this.editButton,
    required this.name,
    required this.shortName,
    required this.description,
    required this.form,
    required this.equipment,
    required this.equipmentNames,
    required this.measure,
    required this.measureNames,
    required this.perSide,
    required this.perSideDetail,
    required this.oneDumbbell,
    required this.likeHeading,
    required this.muscles,
    required this.musclesHeading,
    required this.musclesHint,
    required this.addMuscle,
    required this.removeMuscle,
    required this.musclesNeeded,
    required this.nameNeeded,
    required this.whatItIs,
    required this.howTo,
    required this.worksHeading,
    required this.worksHint,
    required this.worksPast,
    required this.tickOne,
    required this.musclesPrompt,
    required this.optional,
    required this.bothNeeded,
    required this.tickMore,
    required this.nameTaken,
    required this.exists,
    required this.existsUse,
    required this.schlifts,
    required this.remove,
    required this.removeTitle,
    required this.removeBody,
    required this.removeConfirm,
    required this.cancel,
    required this.hasHistory,
    required this.failed,
  });
}

class CopyExerciseEditorMeasureNames {
  final String reps;
  final String seconds;
  final String metres;
  const CopyExerciseEditorMeasureNames({
    required this.reps,
    required this.seconds,
    required this.metres,
  });
}

class CopyExerciseEditorEquipmentNames {
  final String barbell;
  final String dumbbell;
  final String machine;
  final String cable;
  final String bodyweight;
  final String band;
  const CopyExerciseEditorEquipmentNames({
    required this.barbell,
    required this.dumbbell,
    required this.machine,
    required this.cable,
    required this.bodyweight,
    required this.band,
  });
}

class CopyMuscles {
  final String row;
  final String showFace;
  final String figureM;
  final String figureF;
  final String rowSub;
  final String title;
  final String trackedSub;
  final String untrackedSub;
  final String add;
  final String newTitle;
  final String name;
  final String shortName;
  final String region;
  final CopyMusclesRegions regions;
  final String tracked;
  final String trackedDetail;
  final String weeklySets;
  final String programmeDefault;
  final String useProgramme;
  final String targetLow;
  final String targetHigh;
  final String recovery;
  final String recoveryHours;
  final String lifts;
  final String liftsHeading;
  final String liftsNone;
  final String liftShare;
  final String remove;
  final String removeBlocked;
  final String nameNeeded;
  const CopyMuscles({
    required this.row,
    required this.showFace,
    required this.figureM,
    required this.figureF,
    required this.rowSub,
    required this.title,
    required this.trackedSub,
    required this.untrackedSub,
    required this.add,
    required this.newTitle,
    required this.name,
    required this.shortName,
    required this.region,
    required this.regions,
    required this.tracked,
    required this.trackedDetail,
    required this.weeklySets,
    required this.programmeDefault,
    required this.useProgramme,
    required this.targetLow,
    required this.targetHigh,
    required this.recovery,
    required this.recoveryHours,
    required this.lifts,
    required this.liftsHeading,
    required this.liftsNone,
    required this.liftShare,
    required this.remove,
    required this.removeBlocked,
    required this.nameNeeded,
  });
}

class CopyMusclesRegions {
  final String chest;
  final String back;
  final String shoulders;
  final String arms;
  final String legs;
  final String glutes;
  final String core;
  const CopyMusclesRegions({
    required this.chest,
    required this.back,
    required this.shoulders,
    required this.arms,
    required this.legs,
    required this.glutes,
    required this.core,
  });
}

class CopyWorkouts {
  final String row;
  final String rowSub;
  final String title;
  final String notInRotation;
  final String minutes;
  final String from;
  final String change;
  final String prose;
  final String proseOne;
  final String proseWarm;
  final String proseCold;
  const CopyWorkouts({
    required this.row,
    required this.rowSub,
    required this.title,
    required this.notInRotation,
    required this.minutes,
    required this.from,
    required this.change,
    required this.prose,
    required this.proseOne,
    required this.proseWarm,
    required this.proseCold,
  });
}

class CopyUnsaved {
  final String title;
  final String body;
  final String stay;
  final String leave;
  const CopyUnsaved({
    required this.title,
    required this.body,
    required this.stay,
    required this.leave,
  });
}

class CopyPhases {
  final String now;
  final String row;
  final String rowNone;
  final String title;
  final String none;
  final String add;
  final String newName;
  final String week;
  final String weeks;
  final String line;
  final String lineThen;
  final String deloadNow;
  final String deloadNowSub;
  final String name;
  final String weeksLabel;
  final String scaleLabel;
  final String start;
  final String startSub;
  final String remove;
  final String removeTitle;
  final String removeBody;
  final String removeConfirm;
  final String removeCancel;
  const CopyPhases({
    required this.now,
    required this.row,
    required this.rowNone,
    required this.title,
    required this.none,
    required this.add,
    required this.newName,
    required this.week,
    required this.weeks,
    required this.line,
    required this.lineThen,
    required this.deloadNow,
    required this.deloadNowSub,
    required this.name,
    required this.weeksLabel,
    required this.scaleLabel,
    required this.start,
    required this.startSub,
    required this.remove,
    required this.removeTitle,
    required this.removeBody,
    required this.removeConfirm,
    required this.removeCancel,
  });
}

class CopyRules {
  final String programRow;
  final String programRowSub;
  final String homeRow;
  final String homeRowSub;
  final String save;
  final String failed;
  final String problem;
  final String liftsEmpty;
  final String liftOverride;
  final String liftOverrideSub;
  final String progressionHeading;
  final String kindEstimatedMax;
  final String kindEstimatedMaxSub;
  final String kindLinear;
  final String kindLinearSub;
  final String kindDouble;
  final String kindDoubleSub;
  final String kindPercentOfMax;
  final String kindPercentOfMaxSub;
  final String kindCycle;
  final String kindCycleSub;
  final String kindFixed;
  final String kindFixedSub;
  final String kindFormula;
  final String kindFormulaSub;
  final String sets;
  final String reps;
  final String repLow;
  final String repHigh;
  final String repStep;
  final String increment;
  final String weight;
  final String deloadAfter;
  final String deloadTo;
  final String cycleStep;
  final String cycleFraction;
  final String addStep;
  final String removeStep;
  final String rest;
  final String warmups;
  final String schemeHeading;
  final String lineSets;
  final String lineReps;
  final String lineRest;
  final String lineWarmups;
  final String lineProgression;
  final String lineScheme;
  final String lineAnswers;
  final String lineHint;
  final String answersHeading;
  final String answersAsk;
  final String answersNote;
  final String answersOff;
  final String hintTitle;
  final String hintExample;
  final String schemeOwn;
  final String schemeEdit;
  final String settingsDefaultsTitle;
  final String shortLinear;
  final String shortDouble;
  final String shortPercentOfMax;
  final String shortFixed;
  final String shortCycle;
  final String shortEstimatedMax;
  final String useLevel;
  final String settingsLine;
  final String levelDefaults;
  final String levelLift;
  final String levelPhase;
  final String levelPhaseLift;
  final String levelWorkout;
  final String versionUsual;
  final String configTitle;
  final String headLift;
  final String on;
  final String off;
  final String deloadWeeks;
  final String deloadScale;
  final String tempo;
  final String lineTempo;
  final String linePerSide;
  final String none;
  final String stepsTitle;
  final String stepKind;
  final String roleWorking;
  final String roleTop;
  final String roleBackoff;
  final String roleDrop;
  final String roleMini;
  final String roleAmrap;
  final String roleWorkingMany;
  final String roleTopMany;
  final String roleBackoffMany;
  final String roleAmrapMany;
  final String schemeStraight;
  final CopyRulesSchemeNames schemeNames;
  final String count;
  final String countRest;
  final String stepReps;
  final String fraction;
  final String stepRest;
  final String every;
  final String nextHeading;
  final String nextTitle;
  final String nextVolume;
  final String nextVolumeSub;
  final String nextSequence;
  final String nextSequenceSub;
  final String nextSchedule;
  final String nextScheduleSub;
  final String restHours;
  final String restHoursValue;
  final String scheduleRest;
  final String targetsRow;
  final String targetLow;
  final String targetHigh;
  final String recoveryDefault;
  final List<String> days;
  const CopyRules({
    required this.programRow,
    required this.programRowSub,
    required this.homeRow,
    required this.homeRowSub,
    required this.save,
    required this.failed,
    required this.problem,
    required this.liftsEmpty,
    required this.liftOverride,
    required this.liftOverrideSub,
    required this.progressionHeading,
    required this.kindEstimatedMax,
    required this.kindEstimatedMaxSub,
    required this.kindLinear,
    required this.kindLinearSub,
    required this.kindDouble,
    required this.kindDoubleSub,
    required this.kindPercentOfMax,
    required this.kindPercentOfMaxSub,
    required this.kindCycle,
    required this.kindCycleSub,
    required this.kindFixed,
    required this.kindFixedSub,
    required this.kindFormula,
    required this.kindFormulaSub,
    required this.sets,
    required this.reps,
    required this.repLow,
    required this.repHigh,
    required this.repStep,
    required this.increment,
    required this.weight,
    required this.deloadAfter,
    required this.deloadTo,
    required this.cycleStep,
    required this.cycleFraction,
    required this.addStep,
    required this.removeStep,
    required this.rest,
    required this.warmups,
    required this.schemeHeading,
    required this.lineSets,
    required this.lineReps,
    required this.lineRest,
    required this.lineWarmups,
    required this.lineProgression,
    required this.lineScheme,
    required this.lineAnswers,
    required this.lineHint,
    required this.answersHeading,
    required this.answersAsk,
    required this.answersNote,
    required this.answersOff,
    required this.hintTitle,
    required this.hintExample,
    required this.schemeOwn,
    required this.schemeEdit,
    required this.settingsDefaultsTitle,
    required this.shortLinear,
    required this.shortDouble,
    required this.shortPercentOfMax,
    required this.shortFixed,
    required this.shortCycle,
    required this.shortEstimatedMax,
    required this.useLevel,
    required this.settingsLine,
    required this.levelDefaults,
    required this.levelLift,
    required this.levelPhase,
    required this.levelPhaseLift,
    required this.levelWorkout,
    required this.versionUsual,
    required this.configTitle,
    required this.headLift,
    required this.on,
    required this.off,
    required this.deloadWeeks,
    required this.deloadScale,
    required this.tempo,
    required this.lineTempo,
    required this.linePerSide,
    required this.none,
    required this.stepsTitle,
    required this.stepKind,
    required this.roleWorking,
    required this.roleTop,
    required this.roleBackoff,
    required this.roleDrop,
    required this.roleMini,
    required this.roleAmrap,
    required this.roleWorkingMany,
    required this.roleTopMany,
    required this.roleBackoffMany,
    required this.roleAmrapMany,
    required this.schemeStraight,
    required this.schemeNames,
    required this.count,
    required this.countRest,
    required this.stepReps,
    required this.fraction,
    required this.stepRest,
    required this.every,
    required this.nextHeading,
    required this.nextTitle,
    required this.nextVolume,
    required this.nextVolumeSub,
    required this.nextSequence,
    required this.nextSequenceSub,
    required this.nextSchedule,
    required this.nextScheduleSub,
    required this.restHours,
    required this.restHoursValue,
    required this.scheduleRest,
    required this.targetsRow,
    required this.targetLow,
    required this.targetHigh,
    required this.recoveryDefault,
    required this.days,
  });
}

class CopyRulesSchemeNames {
  final String straight;
  final String topBackoff;
  final String plusSet;
  final String pyramid;
  final String dropFinish;
  final String myo;
  final String cluster;
  final String emom;
  const CopyRulesSchemeNames({
    required this.straight,
    required this.topBackoff,
    required this.plusSet,
    required this.pyramid,
    required this.dropFinish,
    required this.myo,
    required this.cluster,
    required this.emom,
  });
}

class CopyConnectAi {
  final String title;
  final String peasant;
  final String peasantButton;
  final String dismiss;
  final String assistantsBody;
  final String assistantsEmpty;
  final String assistantsOffline;
  final String lastUsed;
  final String neverUsed;
  final String revoke;
  final String revokeFailed;
  const CopyConnectAi({
    required this.title,
    required this.peasant,
    required this.peasantButton,
    required this.dismiss,
    required this.assistantsBody,
    required this.assistantsEmpty,
    required this.assistantsOffline,
    required this.lastUsed,
    required this.neverUsed,
    required this.revoke,
    required this.revokeFailed,
  });
}

class CopyChanges {
  final String homeFrom;
  final String moreLine;
  final String programChanged;
  final String pageTitle;
  final String headingWorkout;
  final String headingProgram;
  final String headingSetWeight;
  final String headingBodyWeight;
  final String headingPhase;
  final String headingDiscard;
  final String headingSort;
  final String headingExercise;
  final String headingExerciseUpdate;
  final String headingExerciseRemove;
  final String headingGroups;
  final String headingOther;
  final String partWorkout;
  final String partAlways;
  final String partIn;
  final String from;
  final String senderVia;
  final String senderYours;
  final String deny;
  final String accept;
  final String dismiss;
  final String answerFailed;
  final String nothingNew;
  final String heldByPhase;
  final String programMoved;
  final String discarded;
  final String week;
  final String was;
  final String workoutAdded;
  final String workoutChanged;
  final String workoutRemoved;
  final String made;
  final String members;
  final String target;
  final String targetValue;
  final String onHome;
  final String order;
  final String equipment;
  final String words;
  final String wordsChanged;
  final String similar;
  final String countsPast;
  final String exerciseTaken;
  final String groupTaken;
  final String gone;
  final String ruleNewLift;
  final String ruleRest;
  final String ruleOther;
  final String numberLine;
  final String ruleEstimatedMax;
  final String ruleFixed;
  final String ruleLinear;
  final String rulePercentOfMax;
  final String ruleDouble;
  final String ruleCycle;
  final String ruleFormula;
  final String ruleStepDefault;
  final String ruleDeload;
  final String ruleScheme;
  final String ruleAnswers;
  final String ruleHint;
  final String ruleHintGone;
  const CopyChanges({
    required this.homeFrom,
    required this.moreLine,
    required this.programChanged,
    required this.pageTitle,
    required this.headingWorkout,
    required this.headingProgram,
    required this.headingSetWeight,
    required this.headingBodyWeight,
    required this.headingPhase,
    required this.headingDiscard,
    required this.headingSort,
    required this.headingExercise,
    required this.headingExerciseUpdate,
    required this.headingExerciseRemove,
    required this.headingGroups,
    required this.headingOther,
    required this.partWorkout,
    required this.partAlways,
    required this.partIn,
    required this.from,
    required this.senderVia,
    required this.senderYours,
    required this.deny,
    required this.accept,
    required this.dismiss,
    required this.answerFailed,
    required this.nothingNew,
    required this.heldByPhase,
    required this.programMoved,
    required this.discarded,
    required this.week,
    required this.was,
    required this.workoutAdded,
    required this.workoutChanged,
    required this.workoutRemoved,
    required this.made,
    required this.members,
    required this.target,
    required this.targetValue,
    required this.onHome,
    required this.order,
    required this.equipment,
    required this.words,
    required this.wordsChanged,
    required this.similar,
    required this.countsPast,
    required this.exerciseTaken,
    required this.groupTaken,
    required this.gone,
    required this.ruleNewLift,
    required this.ruleRest,
    required this.ruleOther,
    required this.numberLine,
    required this.ruleEstimatedMax,
    required this.ruleFixed,
    required this.ruleLinear,
    required this.rulePercentOfMax,
    required this.ruleDouble,
    required this.ruleCycle,
    required this.ruleFormula,
    required this.ruleStepDefault,
    required this.ruleDeload,
    required this.ruleScheme,
    required this.ruleAnswers,
    required this.ruleHint,
    required this.ruleHintGone,
  });
}

class CopyLiftInfo {
  final String open;
  final String none;
  final String noWords;
  final String hidden;
  final String deep;
  final String others;
  final String othersSub;
  final String twin;
  final String twinSub;
  final String twinTitle;
  final String twinBody;
  final String twinConfirm;
  final String twinCancel;
  final String noPicture;
  final String works;
  final String worksHelped;
  final String joined;
  const CopyLiftInfo({
    required this.open,
    required this.none,
    required this.noWords,
    required this.hidden,
    required this.deep,
    required this.others,
    required this.othersSub,
    required this.twin,
    required this.twinSub,
    required this.twinTitle,
    required this.twinBody,
    required this.twinConfirm,
    required this.twinCancel,
    required this.noPicture,
    required this.works,
    required this.worksHelped,
    required this.joined,
  });
}

class CopyExerciseLog {
  final String row;
  final String title;
  final String lifts;
  final String notes;
  final String empty;
  const CopyExerciseLog({
    required this.row,
    required this.title,
    required this.lifts,
    required this.notes,
    required this.empty,
  });
}

class CopyAppIcon {
  final String title;
  final String settingsSub;
  final String ready;
  final String lifting;
  final String resting;
  final String yapping;
  final String prideName;
  final String pride;
  final String use;
  final String inUse;
  const CopyAppIcon({
    required this.title,
    required this.settingsSub,
    required this.ready,
    required this.lifting,
    required this.resting,
    required this.yapping,
    required this.prideName,
    required this.pride,
    required this.use,
    required this.inUse,
  });
}

class CopyWorkoutStatus {
  final String title;
  final String body;
  final CopyWorkoutStatusShort short;
  final CopyWorkoutStatusGlyph glyph;
  const CopyWorkoutStatus({
    required this.title,
    required this.body,
    required this.short,
    required this.glyph,
  });
}

class CopyWorkoutStatusGlyph {
  final String ready;
  final String lifting;
  final String resting;
  final String yapping;
  const CopyWorkoutStatusGlyph({
    required this.ready,
    required this.lifting,
    required this.resting,
    required this.yapping,
  });
}

class CopyWorkoutStatusShort {
  final String ready;
  final String lifting;
  final String resting;
  final String yapping;
  const CopyWorkoutStatusShort({
    required this.ready,
    required this.lifting,
    required this.resting,
    required this.yapping,
  });
}

class CopyQuotes {
  final String title;
  final String newQuote;
  final String newTitle;
  final String none;
  final String loadFailed;
  final String about;
  final String waiting;
  final String accepted;
  final String declined;
  final String label;
  final String hint;
  final String note;
  final String send;
  final String failed;
  final String thanks;
  final String done;
  const CopyQuotes({
    required this.title,
    required this.newQuote,
    required this.newTitle,
    required this.none,
    required this.loadFailed,
    required this.about,
    required this.waiting,
    required this.accepted,
    required this.declined,
    required this.label,
    required this.hint,
    required this.note,
    required this.send,
    required this.failed,
    required this.thanks,
    required this.done,
  });
}

class CopyMotivation {
  final String button;
  final String title;
  final String close;
  final String by;
  final String suggest;
  final String quotesBy;
  final List<String> quotes;
  const CopyMotivation({
    required this.button,
    required this.title,
    required this.close,
    required this.by,
    required this.suggest,
    required this.quotesBy,
    required this.quotes,
  });
}

class CopyMaths {
  final String title;
  final String estimationLabel;
  final String estimationTitle;
  final String estimationBody;
  final String formulaLabel;
  final String formula;
  final String termMet;
  final String termConstant;
  final String termWeight;
  final String termMinutes;
  final String termDivisor;
  final String yourEstimateLabel;
  final String example;
  final String exampleResult;
  final String activeNote;
  final String noWeight;
  final String tonnageLabel;
  final String tonnageTitle;
  final String tonnageBody;
  final String musclesLabel;
  final String musclesTitle;
  final String musclesBody;
  final String accuracyLabel;
  final String accuracyTitle;
  final String accuracyBody;
  final String referencesLabel;
  final List<String> references;
  const CopyMaths({
    required this.title,
    required this.estimationLabel,
    required this.estimationTitle,
    required this.estimationBody,
    required this.formulaLabel,
    required this.formula,
    required this.termMet,
    required this.termConstant,
    required this.termWeight,
    required this.termMinutes,
    required this.termDivisor,
    required this.yourEstimateLabel,
    required this.example,
    required this.exampleResult,
    required this.activeNote,
    required this.noWeight,
    required this.tonnageLabel,
    required this.tonnageTitle,
    required this.tonnageBody,
    required this.musclesLabel,
    required this.musclesTitle,
    required this.musclesBody,
    required this.accuracyLabel,
    required this.accuracyTitle,
    required this.accuracyBody,
    required this.referencesLabel,
    required this.references,
  });
}

class CopyLearn {
  final String heading;
  final String tutorial;
  final String tutorialSub;
  final String workoutTutorial;
  final String workoutTutorialSub;
  final String maths;
  final String mathsSub;
  const CopyLearn({
    required this.heading,
    required this.tutorial,
    required this.tutorialSub,
    required this.workoutTutorial,
    required this.workoutTutorialSub,
    required this.maths,
    required this.mathsSub,
  });
}

class CopyPlateColours {
  final String title;
  final String red;
  final String blue;
  final String green;
  final String yellow;
  final String amber;
  final String orange;
  final String purple;
  final String pink;
  final String teal;
  final String white;
  final String lightGrey;
  final String grey;
  final String darkGrey;
  final String black;
  final String brown;
  final String custom;
  const CopyPlateColours({
    required this.title,
    required this.red,
    required this.blue,
    required this.green,
    required this.yellow,
    required this.amber,
    required this.orange,
    required this.purple,
    required this.pink,
    required this.teal,
    required this.white,
    required this.lightGrey,
    required this.grey,
    required this.darkGrey,
    required this.black,
    required this.brown,
    required this.custom,
  });
}

class CopyAddPasskey {
  final String title;
  final String unlockBody;
  final String unlockButton;
  final String body;
  final String name;
  final String nameHint;
  final String nameRequired;
  final String submit;
  final String adding;
  final String mistakes;
  const CopyAddPasskey({
    required this.title,
    required this.unlockBody,
    required this.unlockButton,
    required this.body,
    required this.name,
    required this.nameHint,
    required this.nameRequired,
    required this.submit,
    required this.adding,
    required this.mistakes,
  });
}

class CopyPasskeys {
  final String title;
  final String none;
  final String add;
  final String unnamed;
  final String added;
  final String transportInternal;
  final String transportUsb;
  final String transportNfc;
  final String transportBle;
  final String transportHybrid;
  final String onlyOne;
  final String loadFailed;
  final String deleteFailed;
  final String deleteTitle;
  final String deleteWarning;
  final String deleteBody;
  final String deleteCancel;
  final String deleteConfirm;
  const CopyPasskeys({
    required this.title,
    required this.none,
    required this.add,
    required this.unnamed,
    required this.added,
    required this.transportInternal,
    required this.transportUsb,
    required this.transportNfc,
    required this.transportBle,
    required this.transportHybrid,
    required this.onlyOne,
    required this.loadFailed,
    required this.deleteFailed,
    required this.deleteTitle,
    required this.deleteWarning,
    required this.deleteBody,
    required this.deleteCancel,
    required this.deleteConfirm,
  });
}

class CopyProfileMarker {
  final String title;
  final String heading;
  final String body;
  final String refresh;
  final String save;
  final String saveFailed;
  final String unsavedTitle;
  final String unsavedBody;
  final String unsavedDiscard;
  final String unsavedKeep;
  const CopyProfileMarker({
    required this.title,
    required this.heading,
    required this.body,
    required this.refresh,
    required this.save,
    required this.saveFailed,
    required this.unsavedTitle,
    required this.unsavedBody,
    required this.unsavedDiscard,
    required this.unsavedKeep,
  });
}

class CopyProgram {
  final String title;
  final String setBy;
  final String setOn;
  final String builtin;
  final String currentHeading;
  final String export;
  final String authorApp;
  final String authorBuiltin;
  final String authorAssistant;
  final String historyRow;
  final String historyRowSub;
  final String historyHeading;
  final String historyEmpty;
  final String reset;
  final String resetTitle;
  final String resetBody;
  final String resetConfirm;
  final String resetFailed;
  final String copy;
  final String current;
  final String use;
  final String useTitle;
  final String useBody;
  final String useConfirm;
  final String useFailed;
  final String loadFailed;
  const CopyProgram({
    required this.title,
    required this.setBy,
    required this.setOn,
    required this.builtin,
    required this.currentHeading,
    required this.export,
    required this.authorApp,
    required this.authorBuiltin,
    required this.authorAssistant,
    required this.historyRow,
    required this.historyRowSub,
    required this.historyHeading,
    required this.historyEmpty,
    required this.reset,
    required this.resetTitle,
    required this.resetBody,
    required this.resetConfirm,
    required this.resetFailed,
    required this.copy,
    required this.current,
    required this.use,
    required this.useTitle,
    required this.useBody,
    required this.useConfirm,
    required this.useFailed,
    required this.loadFailed,
  });
}

class CopySettings {
  final String title;
  final String personalise;
  final String account;
  final String behind;
  final String weightUnit;
  final String pounds;
  final String poundsSub;
  final String kilograms;
  final String kilogramsSub;
  final String barbell;
  final String body;
  final String bodySub;
  final String plateColours;
  final String plateColoursSub;
  final String sync;
  final String syncUpToDate;
  final String syncSending;
  final String syncOffline;
  final String syncOfflineWaiting;
  final String passkeys;
  final String passkeysSub;
  final String importExportSub;
  final String sound;
  final String soundSub;
  final String tapFeel;
  final String tapFeelSub;
  final String debug;
  final String debugSub;
  final String logs;
  final String logsSub;
  final String buildInfo;
  final String buildInfoSub;
  const CopySettings({
    required this.title,
    required this.personalise,
    required this.account,
    required this.behind,
    required this.weightUnit,
    required this.pounds,
    required this.poundsSub,
    required this.kilograms,
    required this.kilogramsSub,
    required this.barbell,
    required this.body,
    required this.bodySub,
    required this.plateColours,
    required this.plateColoursSub,
    required this.sync,
    required this.syncUpToDate,
    required this.syncSending,
    required this.syncOffline,
    required this.syncOfflineWaiting,
    required this.passkeys,
    required this.passkeysSub,
    required this.importExportSub,
    required this.sound,
    required this.soundSub,
    required this.tapFeel,
    required this.tapFeelSub,
    required this.debug,
    required this.debugSub,
    required this.logs,
    required this.logsSub,
    required this.buildInfo,
    required this.buildInfoSub,
  });
}

class CopySummary {
  final String title;
  final String loadFailed;
  final String retry;
  final String duration;
  final String kcal;
  final String heartFigures;
  final String total;
  final String setsCount;
  final String shareRecord;
  final String shareAchievement;
  const CopySummary({
    required this.title,
    required this.loadFailed,
    required this.retry,
    required this.duration,
    required this.kcal,
    required this.heartFigures,
    required this.total,
    required this.setsCount,
    required this.shareRecord,
    required this.shareAchievement,
  });
}

class CopyShare {
  final String button;
  final String title;
  final String wordmark;
  final String bestSet;
  final String barbell;
  final String stats;
  final String workout;
  final String recordChip;
  final String together;
  final String numbers;
  final String heartRate;
  final String muscles;
  final String receipt;
  final String records;
  final String achievements;
  final String achievementsOne;
  final String fullWorkout;
  final String badge;
  final String pills;
  final String edge;
  final String split;
  final String ring;
  final String yap;
  final String stamp;
  final String quote;
  final String yapLine;
  final String yapSub;
  final String cars;
  final String carsLead;
  final String carsOne;
  final String carsMany;
  final String pianosOne;
  final String pianosMany;
  final String carsTotal;
  final String boarding;
  final String passWarmup;
  final String passFlight;
  final String passDate;
  final String passBoards;
  final String passBaggage;
  final String facts;
  final String factsServings;
  final String factsServing;
  final String factsAmount;
  final String factsShare;
  final String factsExcuses;
  final String factsNote;
  final String strip;
  final String showHeart;
  final String bpmUnit;
  final String showLifts;
  final String recordsOne;
  final String recordsMany;
  final String recordHeaviest;
  final String recordMax;
  final String recordReps;
  final String recordVolume;
  final String recordWorkoutVolume;
  final String recordWas;
  final String recordTag;
  final String achievementTag;
  final String cutout;
  final String inkLight;
  final String inkDark;
  final String inkPaper;
  final String inkOrange;
  final String plateColours;
  final String showWeights;
  final String showWarmups;
  final String showFigures;
  final String close;
  final String options;
  final String colour;
  final String align;
  final String alignLeft;
  final String alignCenter;
  final String alignRight;
  final String lift;
  final String save;
  final String saved;
  final String plate;
  final String words;
  final String video;
  final String videoSaved;
  final String copy;
  final String more;
  final String file;
  final String message;
  final String failed;
  final String record;
  final String topSet;
  final String volume;
  final String time;
  final String sets;
  final String reps;
  final String kcal;
  final String minutes;
  final String avgHr;
  final String avgBpm;
  final String maxHr;
  final String musclesWorked;
  final String setsUnit;
  final String repsUnit;
  final String withNames;
  final String and;
  final String total;
  final String thanks;
  final String weekdays;
  final String months;
  const CopyShare({
    required this.button,
    required this.title,
    required this.wordmark,
    required this.bestSet,
    required this.barbell,
    required this.stats,
    required this.workout,
    required this.recordChip,
    required this.together,
    required this.numbers,
    required this.heartRate,
    required this.muscles,
    required this.receipt,
    required this.records,
    required this.achievements,
    required this.achievementsOne,
    required this.fullWorkout,
    required this.badge,
    required this.pills,
    required this.edge,
    required this.split,
    required this.ring,
    required this.yap,
    required this.stamp,
    required this.quote,
    required this.yapLine,
    required this.yapSub,
    required this.cars,
    required this.carsLead,
    required this.carsOne,
    required this.carsMany,
    required this.pianosOne,
    required this.pianosMany,
    required this.carsTotal,
    required this.boarding,
    required this.passWarmup,
    required this.passFlight,
    required this.passDate,
    required this.passBoards,
    required this.passBaggage,
    required this.facts,
    required this.factsServings,
    required this.factsServing,
    required this.factsAmount,
    required this.factsShare,
    required this.factsExcuses,
    required this.factsNote,
    required this.strip,
    required this.showHeart,
    required this.bpmUnit,
    required this.showLifts,
    required this.recordsOne,
    required this.recordsMany,
    required this.recordHeaviest,
    required this.recordMax,
    required this.recordReps,
    required this.recordVolume,
    required this.recordWorkoutVolume,
    required this.recordWas,
    required this.recordTag,
    required this.achievementTag,
    required this.cutout,
    required this.inkLight,
    required this.inkDark,
    required this.inkPaper,
    required this.inkOrange,
    required this.plateColours,
    required this.showWeights,
    required this.showWarmups,
    required this.showFigures,
    required this.close,
    required this.options,
    required this.colour,
    required this.align,
    required this.alignLeft,
    required this.alignCenter,
    required this.alignRight,
    required this.lift,
    required this.save,
    required this.saved,
    required this.plate,
    required this.words,
    required this.video,
    required this.videoSaved,
    required this.copy,
    required this.more,
    required this.file,
    required this.message,
    required this.failed,
    required this.record,
    required this.topSet,
    required this.volume,
    required this.time,
    required this.sets,
    required this.reps,
    required this.kcal,
    required this.minutes,
    required this.avgHr,
    required this.avgBpm,
    required this.maxHr,
    required this.musclesWorked,
    required this.setsUnit,
    required this.repsUnit,
    required this.withNames,
    required this.and,
    required this.total,
    required this.thanks,
    required this.weekdays,
    required this.months,
  });
}

class CopyHuged {
  final String title;
  final String whose;
  final String cardSub;
  final String close;
  final String back;
  final String next;
  final String cover;
  final String coverGo;
  final String times;
  final String timesOne;
  final String hours;
  final String hoursOne;
  final String sets;
  final String setsOne;
  final String gap;
  final String days;
  final String joined;
  final String weight;
  final String thing;
  final CopyHugedThings things;
  final String favourite;
  final String favouriteMost;
  final String favouriteSome;
  final String favouriteAll;
  final String favouriteOne;
  final String favouriteFew;
  final String favouriteRest;
  final String grew;
  final String grewLittle;
  final String grewFromTo;
  final String reps;
  final String repsOne;
  final String bests;
  final String bestsOne;
  final String bestsLegs;
  final String bestsRest;
  final String heaviest;
  final String heaviestSub;
  final String heaviestLeast;
  final String when;
  final String whenHour;
  final String whenHour24;
  final String whenOf;
  final String streak;
  final String streakTwice;
  final String streakTimes;
  final String dayOnce;
  final String dayNever;
  final String yapped;
  final String yappedSub;
  final String lifting;
  final String notLifting;
  final String yapLunch;
  final String yapLongest;
  final String bro;
  final String broTie;
  final String broSub;
  final String broSubClose;
  final String broSubOne;
  final String broTieBoth;
  final String broTieBothOne;
  final String broTieAll;
  final String broTieAllOne;
  final String broText;
  final String workouts;
  final String workoutsOne;
  final String plates;
  final String platesOne;
  final String platesSub;
  final String platesMore;
  final String rowWorkouts;
  final String rowHours;
  final String rowFavourite;
  final String rowGrew;
  final String rowStreak;
  final String rowYapped;
  final String rowBros;
  final String rowBro;
  final String rowBest;
  final String rowWeight;
  final String weeks;
  final String weightsShow;
  final String weightsHide;
  final String again;
  final String reminderTitle;
  final String reminderBody;
  const CopyHuged({
    required this.title,
    required this.whose,
    required this.cardSub,
    required this.close,
    required this.back,
    required this.next,
    required this.cover,
    required this.coverGo,
    required this.times,
    required this.timesOne,
    required this.hours,
    required this.hoursOne,
    required this.sets,
    required this.setsOne,
    required this.gap,
    required this.days,
    required this.joined,
    required this.weight,
    required this.thing,
    required this.things,
    required this.favourite,
    required this.favouriteMost,
    required this.favouriteSome,
    required this.favouriteAll,
    required this.favouriteOne,
    required this.favouriteFew,
    required this.favouriteRest,
    required this.grew,
    required this.grewLittle,
    required this.grewFromTo,
    required this.reps,
    required this.repsOne,
    required this.bests,
    required this.bestsOne,
    required this.bestsLegs,
    required this.bestsRest,
    required this.heaviest,
    required this.heaviestSub,
    required this.heaviestLeast,
    required this.when,
    required this.whenHour,
    required this.whenHour24,
    required this.whenOf,
    required this.streak,
    required this.streakTwice,
    required this.streakTimes,
    required this.dayOnce,
    required this.dayNever,
    required this.yapped,
    required this.yappedSub,
    required this.lifting,
    required this.notLifting,
    required this.yapLunch,
    required this.yapLongest,
    required this.bro,
    required this.broTie,
    required this.broSub,
    required this.broSubClose,
    required this.broSubOne,
    required this.broTieBoth,
    required this.broTieBothOne,
    required this.broTieAll,
    required this.broTieAllOne,
    required this.broText,
    required this.workouts,
    required this.workoutsOne,
    required this.plates,
    required this.platesOne,
    required this.platesSub,
    required this.platesMore,
    required this.rowWorkouts,
    required this.rowHours,
    required this.rowFavourite,
    required this.rowGrew,
    required this.rowStreak,
    required this.rowYapped,
    required this.rowBros,
    required this.rowBro,
    required this.rowBest,
    required this.rowWeight,
    required this.weeks,
    required this.weightsShow,
    required this.weightsHide,
    required this.again,
    required this.reminderTitle,
    required this.reminderBody,
  });
}

class CopyHugedThings {
  final CopyHugedThingsPiano piano;
  final CopyHugedThingsCow cow;
  final CopyHugedThingsHotTub hotTub;
  final CopyHugedThingsElephant elephant;
  final CopyHugedThingsFishFinger fishFinger;
  final CopyHugedThingsMoai moai;
  final CopyHugedThingsStonehenge stonehenge;
  final CopyHugedThingsTruck truck;
  final CopyHugedThingsShuttle shuttle;
  final CopyHugedThingsBlueWhale blueWhale;
  final CopyHugedThingsJumboJet jumboJet;
  final CopyHugedThingsSpaceStation spaceStation;
  final CopyHugedThingsHundredElephants hundredElephants;
  final CopyHugedThingsTree tree;
  final CopyHugedThingsPool pool;
  final CopyHugedThingsChickens chickens;
  const CopyHugedThings({
    required this.piano,
    required this.cow,
    required this.hotTub,
    required this.elephant,
    required this.fishFinger,
    required this.moai,
    required this.stonehenge,
    required this.truck,
    required this.shuttle,
    required this.blueWhale,
    required this.jumboJet,
    required this.spaceStation,
    required this.hundredElephants,
    required this.tree,
    required this.pool,
    required this.chickens,
  });
}

class CopyHugedThingsChickens {
  final String name;
  final String joke;
  const CopyHugedThingsChickens({required this.name, required this.joke});
}

class CopyHugedThingsPool {
  final String name;
  final String joke;
  const CopyHugedThingsPool({required this.name, required this.joke});
}

class CopyHugedThingsTree {
  final String name;
  final String joke;
  const CopyHugedThingsTree({required this.name, required this.joke});
}

class CopyHugedThingsHundredElephants {
  final String name;
  final String joke;
  const CopyHugedThingsHundredElephants({
    required this.name,
    required this.joke,
  });
}

class CopyHugedThingsSpaceStation {
  final String name;
  final String joke;
  const CopyHugedThingsSpaceStation({required this.name, required this.joke});
}

class CopyHugedThingsJumboJet {
  final String name;
  final String joke;
  const CopyHugedThingsJumboJet({required this.name, required this.joke});
}

class CopyHugedThingsBlueWhale {
  final String name;
  final String joke;
  const CopyHugedThingsBlueWhale({required this.name, required this.joke});
}

class CopyHugedThingsShuttle {
  final String name;
  final String joke;
  const CopyHugedThingsShuttle({required this.name, required this.joke});
}

class CopyHugedThingsTruck {
  final String name;
  final String joke;
  const CopyHugedThingsTruck({required this.name, required this.joke});
}

class CopyHugedThingsStonehenge {
  final String name;
  final String joke;
  const CopyHugedThingsStonehenge({required this.name, required this.joke});
}

class CopyHugedThingsMoai {
  final String name;
  final String joke;
  const CopyHugedThingsMoai({required this.name, required this.joke});
}

class CopyHugedThingsFishFinger {
  final String name;
  final String joke;
  const CopyHugedThingsFishFinger({required this.name, required this.joke});
}

class CopyHugedThingsElephant {
  final String name;
  final String joke;
  const CopyHugedThingsElephant({required this.name, required this.joke});
}

class CopyHugedThingsHotTub {
  final String name;
  final String joke;
  const CopyHugedThingsHotTub({required this.name, required this.joke});
}

class CopyHugedThingsCow {
  final String name;
  final String joke;
  const CopyHugedThingsCow({required this.name, required this.joke});
}

class CopyHugedThingsPiano {
  final String name;
  final String joke;
  const CopyHugedThingsPiano({required this.name, required this.joke});
}

class CopyStartup {
  final String exitTitle;
  final String exitBody;
  final String exitCancel;
  final String exitConfirm;
  final String failed;
  final String retry;
  const CopyStartup({
    required this.exitTitle,
    required this.exitBody,
    required this.exitCancel,
    required this.exitConfirm,
    required this.failed,
    required this.retry,
  });
}

class CopyWorkoutPage {
  final String tabLog;
  final String tabHeart;
  final String noHeartRate;
  final String noHeartRateBody;
  final String openWatch;
  final String openWatchShort;
  final String addExercise;
  final String weightAndReps;
  const CopyWorkoutPage({
    required this.tabLog,
    required this.tabHeart,
    required this.noHeartRate,
    required this.noHeartRateBody,
    required this.openWatch,
    required this.openWatchShort,
    required this.addExercise,
    required this.weightAndReps,
  });
}

class CopyHome {
  final String start;
  final String emptyChip;
  final String otherChip;
  final String emptyTitle;
  final String emptyBody;
  final String deleteCancel;
  final String noTemplates;
  final String noTemplatesBody;
  final String createOne;
  const CopyHome({
    required this.start,
    required this.emptyChip,
    required this.otherChip,
    required this.emptyTitle,
    required this.emptyBody,
    required this.deleteCancel,
    required this.noTemplates,
    required this.noTemplatesBody,
    required this.createOne,
  });
}

class CopyBodyRecord {
  final String title;
  final String save;
  final String last;
  final String add;
  final String addTitle;
  final String name;
  final String nameHint;
  final String unit;
  final String unitHint;
  final String addConfirm;
  final String failed;
  const CopyBodyRecord({
    required this.title,
    required this.save,
    required this.last,
    required this.add,
    required this.addTitle,
    required this.name,
    required this.nameHint,
    required this.unit,
    required this.unitHint,
    required this.addConfirm,
    required this.failed,
  });
}

class CopyBody {
  final String title;
  final String record;
  final String weight;
  final String colName;
  final String colNow;
  final String colChange;
  final String colLast;
  final String edit;
  final String measured;
  final String notMeasured;
  final String sync;
  final String synced;
  final String notInHealth;
  final String syncFailed;
  final String yoursNewer;
  final String addHint;
  final String editTitle;
  final String remove;
  final String removeTitle;
  final String removeBody;
  final String cancel;
  final String save;
  const CopyBody({
    required this.title,
    required this.record,
    required this.weight,
    required this.colName,
    required this.colNow,
    required this.colChange,
    required this.colLast,
    required this.edit,
    required this.measured,
    required this.notMeasured,
    required this.sync,
    required this.synced,
    required this.notInHealth,
    required this.syncFailed,
    required this.yoursNewer,
    required this.addHint,
    required this.editTitle,
    required this.remove,
    required this.removeTitle,
    required this.removeBody,
    required this.cancel,
    required this.save,
  });
}

class CopyAgo {
  final String hours;
  final String days;
  final String weeks;
  final String months;
  final String years;
  const CopyAgo({
    required this.hours,
    required this.days,
    required this.weeks,
    required this.months,
    required this.years,
  });
}

class CopyLifts {
  final String title;
  final String workouts;
  final String lifted;
  final String since;
  final String noneInSpan;
  final String max;
  final String best;
  final String empty;
  final String emptyBody;
  final String searchHint;
  final String all;
  final String trendUp;
  final String trendFlat;
  final String showing;
  final String clear;
  final String noneMatch;
  final String colLift;
  final String colNow;
  final String colLast;
  const CopyLifts({
    required this.title,
    required this.workouts,
    required this.lifted,
    required this.since,
    required this.noneInSpan,
    required this.max,
    required this.best,
    required this.empty,
    required this.emptyBody,
    required this.searchHint,
    required this.all,
    required this.trendUp,
    required this.trendFlat,
    required this.showing,
    required this.clear,
    required this.noneMatch,
    required this.colLift,
    required this.colNow,
    required this.colLast,
  });
}

class CopyHistory {
  final String title;
  final String empty;
  final String workouts;
  final String thisWeek;
  final String untitled;
  final String sets;
  final String withPartners;
  final String twoNames;
  final String friends;
  final String today;
  final String yesterday;
  final String daysAgo;
  final String lastWeek;
  final String filter;
  final String gymBros;
  final String workoutNames;
  final String exercises;
  final String searchExercises;
  final String clearFilters;
  final String showWorkouts;
  final String showOne;
  final String someone;
  final String noneMatch;
  const CopyHistory({
    required this.title,
    required this.empty,
    required this.workouts,
    required this.thisWeek,
    required this.untitled,
    required this.sets,
    required this.withPartners,
    required this.twoNames,
    required this.friends,
    required this.today,
    required this.yesterday,
    required this.daysAgo,
    required this.lastWeek,
    required this.filter,
    required this.gymBros,
    required this.workoutNames,
    required this.exercises,
    required this.searchExercises,
    required this.clearFilters,
    required this.showWorkouts,
    required this.showOne,
    required this.someone,
    required this.noneMatch,
  });
}

class CopyTemplateEditor {
  final String newTitle;
  final String editTitle;
  final String nameHint;
  final String empty;
  final String removeLift;
  final String addExercises;
  final String save;
  final String saveFailed;
  final String nameTaken;
  final String superset;
  final String supersetSub;
  final String supersetJoin;
  final String supersetCancel;
  final String supersetLine;
  final String supersetLineRest;
  final String supersetRest;
  final String supersetSplit;
  const CopyTemplateEditor({
    required this.newTitle,
    required this.editTitle,
    required this.nameHint,
    required this.empty,
    required this.removeLift,
    required this.addExercises,
    required this.save,
    required this.saveFailed,
    required this.nameTaken,
    required this.superset,
    required this.supersetSub,
    required this.supersetJoin,
    required this.supersetCancel,
    required this.supersetLine,
    required this.supersetLineRest,
    required this.supersetRest,
    required this.supersetSplit,
  });
}

class CopyErrorDialog {
  final String title;
  final String ok;
  const CopyErrorDialog({required this.title, required this.ok});
}

class CopyUpdateRequired {
  final String title;
  final String body;
  final String button;
  final String pageBody;
  final String present;
  const CopyUpdateRequired({
    required this.title,
    required this.body,
    required this.button,
    required this.pageBody,
    required this.present,
  });
}

class CopyInvite {
  final String invalid;
  const CopyInvite({required this.invalid});
}

class CopyRestNotification {
  final String title;
  final String nextUp;
  final String nextUpWarmup;
  final String allDone;
  final String setTitle;
  final String setBody;
  const CopyRestNotification({
    required this.title,
    required this.nextUp,
    required this.nextUpWarmup,
    required this.allDone,
    required this.setTitle,
    required this.setBody,
  });
}

class CopyTimerNotification {
  final String title;
  final String body;
  const CopyTimerNotification({required this.title, required this.body});
}

class CopyNotifications {
  final String title;
  final String groupWorkout;
  final String groupPeople;
  final String groupSchlift;
  final String status;
  final String statusSub;
  final String rest;
  final String restSub;
  final String timer;
  final String timerSub;
  final String due;
  final String dueSub;
  final String friends;
  final String friendsSub;
  final String requests;
  final String requestsSub;
  final String changes;
  final String changesSub;
  final String replies;
  final String repliesSub;
  final String year;
  final String yearSub;
  const CopyNotifications({
    required this.title,
    required this.groupWorkout,
    required this.groupPeople,
    required this.groupSchlift,
    required this.status,
    required this.statusSub,
    required this.rest,
    required this.restSub,
    required this.timer,
    required this.timerSub,
    required this.due,
    required this.dueSub,
    required this.friends,
    required this.friendsSub,
    required this.requests,
    required this.requestsSub,
    required this.changes,
    required this.changesSub,
    required this.replies,
    required this.repliesSub,
    required this.year,
    required this.yearSub,
  });
}

class CopyChangelog {
  final String title;
  final String sub;
  final String searchHint;
  final String noneFound;
  const CopyChangelog({
    required this.title,
    required this.sub,
    required this.searchHint,
    required this.noneFound,
  });
}

class CopyHealth {
  final String storeAndroid;
  final String storeIos;
  final String uploaded;
  final String uploadFailed;
  const CopyHealth({
    required this.storeAndroid,
    required this.storeIos,
    required this.uploaded,
    required this.uploadFailed,
  });
}

class CopyFollow {
  final String chip;
  final String skipped;
  final String intro;
  final String following;
  final String breakUpBody;
  final String breakUp;
  final String keepFollowing;
  const CopyFollow({
    required this.chip,
    required this.skipped,
    required this.intro,
    required this.following,
    required this.breakUpBody,
    required this.breakUp,
    required this.keepFollowing,
  });
}

class CopyParticipant {
  final String noWorkout;
  const CopyParticipant({required this.noWorkout});
}

class CopyTemplateUpdate {
  final String newConfirm;
  final String nameLabel;
  final String saveFailed;
  const CopyTemplateUpdate({
    required this.newConfirm,
    required this.nameLabel,
    required this.saveFailed,
  });
}

class CopyWeightPicker {
  final String eachDumbbell;
  final String dumbbellTotal;
  final String oneDumbbell;
  const CopyWeightPicker({
    required this.eachDumbbell,
    required this.dumbbellTotal,
    required this.oneDumbbell,
  });
}

class CopyRestNow {
  final String title;
  final String end;
  final String done;
  const CopyRestNow({
    required this.title,
    required this.end,
    required this.done,
  });
}

class CopySetEdit {
  final String warmup;
  final String working;
  final String done;
  final String restAfter;
  final String amrap;
  final String skip;
  final String unskip;
  final String remove;
  final String undo;
  final String close;
  final String hint;
  const CopySetEdit({
    required this.warmup,
    required this.working,
    required this.done,
    required this.restAfter,
    required this.amrap,
    required this.skip,
    required this.unskip,
    required this.remove,
    required this.undo,
    required this.close,
    required this.hint,
  });
}

class CopyLiveEdit {
  final String save;
  final String refusedPace;
  final String refused;
  final String undo;
  final String sets;
  final String whatWeight;
  final String whatReps;
  final String whatSets;
  final String whatRest;
  final String whatEvery;
  final String whatPace;
  final String whatAmrap;
  final String whatAnd;
  final String changed;
  final String added;
  final String removed;
  final String swapped;
  final String order;
  final String superset;
  final String noSuperset;
  final String warmupsSkipped;
  final String accepted;
  const CopyLiveEdit({
    required this.save,
    required this.refusedPace,
    required this.refused,
    required this.undo,
    required this.sets,
    required this.whatWeight,
    required this.whatReps,
    required this.whatSets,
    required this.whatRest,
    required this.whatEvery,
    required this.whatPace,
    required this.whatAmrap,
    required this.whatAnd,
    required this.changed,
    required this.added,
    required this.removed,
    required this.swapped,
    required this.order,
    required this.superset,
    required this.noSuperset,
    required this.warmupsSkipped,
    required this.accepted,
  });
}

class CopySetForm {
  final String reps;
  final String seconds;
  final String metres;
  final String every;
  final String pace;
  final String paceOff;
  final String paceValue;
  final String paceNote;
  final String toSeconds;
  final String toReps;
  final String toEvery;
  final String toRest;
  final String typedSeconds;
  final String less;
  final String more;
  const CopySetForm({
    required this.reps,
    required this.seconds,
    required this.metres,
    required this.every,
    required this.pace,
    required this.paceOff,
    required this.paceValue,
    required this.paceNote,
    required this.toSeconds,
    required this.toReps,
    required this.toEvery,
    required this.toRest,
    required this.typedSeconds,
    required this.less,
    required this.more,
  });
}

class CopyAdjustWeight {
  final String warmupNow;
  final String working;
  final String sets;
  final String done;
  final String remove;
  final String removeTitle;
  final String removeBody;
  final String removeConfirm;
  final String removeCancel;
  final String rest;
  final String amrap;
  final String amrapNone;
  final String amrapLast;
  final String amrapEvery;
  final String oneSet;
  final String swap;
  final String swapTitle;
  final String easier;
  final String harder;
  final String superset;
  final String supersetLeave;
  final String supersetPickTitle;
  final String supersetPickConfirm;
  final String addTitle;
  final String addConfirm;
  final String addFinding;
  const CopyAdjustWeight({
    required this.warmupNow,
    required this.working,
    required this.sets,
    required this.done,
    required this.remove,
    required this.removeTitle,
    required this.removeBody,
    required this.removeConfirm,
    required this.removeCancel,
    required this.rest,
    required this.amrap,
    required this.amrapNone,
    required this.amrapLast,
    required this.amrapEvery,
    required this.oneSet,
    required this.swap,
    required this.swapTitle,
    required this.easier,
    required this.harder,
    required this.superset,
    required this.supersetLeave,
    required this.supersetPickTitle,
    required this.supersetPickConfirm,
    required this.addTitle,
    required this.addConfirm,
    required this.addFinding,
  });
}

class CopyPlates {
  final String eachSide;
  final String fixedBar;
  final String custom;
  const CopyPlates({
    required this.eachSide,
    required this.fixedBar,
    required this.custom,
  });
}

class CopyClockPage {
  final String title;
  final String workout;
  final String addTimer;
  final String addStopwatch;
  final String timer;
  final String stopwatch;
  final String edit;
  final String done;
  final String start;
  final String pause;
  final String reset;
  final String remove;
  final String fullscreen;
  final String exitFullscreen;
  final String planned;
  final String projected;
  final String left;
  const CopyClockPage({
    required this.title,
    required this.workout,
    required this.addTimer,
    required this.addStopwatch,
    required this.timer,
    required this.stopwatch,
    required this.edit,
    required this.done,
    required this.start,
    required this.pause,
    required this.reset,
    required this.remove,
    required this.fullscreen,
    required this.exitFullscreen,
    required this.planned,
    required this.projected,
    required this.left,
  });
}

class CopyWorkoutNotes {
  final String button;
  final String aboutWorkout;
  final String hint;
  final String title;
  final String draftTitle;
  final String editTitle;
  final String submit;
  final String delete;
  final String cancel;
  final String draftTag;
  final String deleteTitle;
  final String workoutNote;
  final String allNotes;
  const CopyWorkoutNotes({
    required this.button,
    required this.aboutWorkout,
    required this.hint,
    required this.title,
    required this.draftTitle,
    required this.editTitle,
    required this.submit,
    required this.delete,
    required this.cancel,
    required this.draftTag,
    required this.deleteTitle,
    required this.workoutNote,
    required this.allNotes,
  });
}

class CopySetLog {
  final String emptyTitle;
  final String emptyBody;
  final String deleteTitle;
  final String deleteBody;
  final String deleteConfirm;
  final String deleteCancel;
  const CopySetLog({
    required this.emptyTitle,
    required this.emptyBody,
    required this.deleteTitle,
    required this.deleteBody,
    required this.deleteConfirm,
    required this.deleteCancel,
  });
}

class CopyReportBug {
  final String title;
  final String whatLabel;
  final String whatHint;
  final String moreLabel;
  final String moreHint;
  final String newTicket;
  final String none;
  final String loadFailed;
  final String ticket;
  final String about;
  final String open;
  final String answered;
  final String closed;
  final String reply;
  final String photoNotLoaded;
  final String noReply;
  final String thanks;
  final String done;
  final String addPhoto;
  final String removePhoto;
  final String photoFailed;
  final String logsNote;
  final String send;
  final String failed;
  const CopyReportBug({
    required this.title,
    required this.whatLabel,
    required this.whatHint,
    required this.moreLabel,
    required this.moreHint,
    required this.newTicket,
    required this.none,
    required this.loadFailed,
    required this.ticket,
    required this.about,
    required this.open,
    required this.answered,
    required this.closed,
    required this.reply,
    required this.photoNotLoaded,
    required this.noReply,
    required this.thanks,
    required this.done,
    required this.addPhoto,
    required this.removePhoto,
    required this.photoFailed,
    required this.logsNote,
    required this.send,
    required this.failed,
  });
}

class CopyFoods {
  final String title;
  final String each;
  final String save;
  final String burger;
  final String burgerEmoji;
  final String avocado;
  final String avocadoEmoji;
  final String meatPie;
  final String meatPieEmoji;
  final String rice;
  final String riceEmoji;
  final String wholeChicken;
  final String wholeChickenEmoji;
  final String wholeHamster;
  final String wholeHamsterEmoji;
  final String regularPotato;
  final String regularPotatoEmoji;
  final String specialPotato;
  final String specialPotatoEmoji;
  final String gummy;
  final String gummyEmoji;
  final String beer;
  final String beerEmoji;
  final String dietCoke;
  final String dietCokeEmoji;
  final String magic;
  final String magicEmoji;
  final String oatLatte;
  final String oatLatteEmoji;
  final String pickle;
  final String pickleEmoji;
  final String octopus;
  final String octopusEmoji;
  final String gasGallon;
  final String gasGallonEmoji;
  final String egg;
  final String eggEmoji;
  final String timTam;
  final String timTamEmoji;
  final String mintSlice;
  final String mintSliceEmoji;
  const CopyFoods({
    required this.title,
    required this.each,
    required this.save,
    required this.burger,
    required this.burgerEmoji,
    required this.avocado,
    required this.avocadoEmoji,
    required this.meatPie,
    required this.meatPieEmoji,
    required this.rice,
    required this.riceEmoji,
    required this.wholeChicken,
    required this.wholeChickenEmoji,
    required this.wholeHamster,
    required this.wholeHamsterEmoji,
    required this.regularPotato,
    required this.regularPotatoEmoji,
    required this.specialPotato,
    required this.specialPotatoEmoji,
    required this.gummy,
    required this.gummyEmoji,
    required this.beer,
    required this.beerEmoji,
    required this.dietCoke,
    required this.dietCokeEmoji,
    required this.magic,
    required this.magicEmoji,
    required this.oatLatte,
    required this.oatLatteEmoji,
    required this.pickle,
    required this.pickleEmoji,
    required this.octopus,
    required this.octopusEmoji,
    required this.gasGallon,
    required this.gasGallonEmoji,
    required this.egg,
    required this.eggEmoji,
    required this.timTam,
    required this.timTamEmoji,
    required this.mintSlice,
    required this.mintSliceEmoji,
  });
}

class CopyMenu {
  final String lifts;
  final String body;
  final String history;
  final String logout;
  final String logoutTitle;
  final String logoutBody;
  final String logoutCancel;
  final String settings;
  final String workouts;
  final String time;
  final String version;
  final String programme;
  final String muscles;
  final String connectAi;
  final String importExport;
  final String reportBug;
  final String motivation;
  final String multiplayer;
  const CopyMenu({
    required this.lifts,
    required this.body,
    required this.history,
    required this.logout,
    required this.logoutTitle,
    required this.logoutBody,
    required this.logoutCancel,
    required this.settings,
    required this.workouts,
    required this.time,
    required this.version,
    required this.programme,
    required this.muscles,
    required this.connectAi,
    required this.importExport,
    required this.reportBug,
    required this.motivation,
    required this.multiplayer,
  });
}

class CopyLeaderboard {
  final String title;
  final String motto;
  final String mottoAlso;
  final String gymStreak;
  final String muscleStreak;
  final String yap;
  final String huger;
  final String gymStreakAbout;
  final String muscleStreakAbout;
  final String yapAbout;
  final String hugerAbout;
  final String warmingUp;
  final String you;
  final String nobody;
  final String failed;
  const CopyLeaderboard({
    required this.title,
    required this.motto,
    required this.mottoAlso,
    required this.gymStreak,
    required this.muscleStreak,
    required this.yap,
    required this.huger,
    required this.gymStreakAbout,
    required this.muscleStreakAbout,
    required this.yapAbout,
    required this.hugerAbout,
    required this.warmingUp,
    required this.you,
    required this.nobody,
    required this.failed,
  });
}

class CopyMotivate {
  final String title;
  final List<String> hints;
  final String send;
  final String sent;
  final String cancel;
  final String from;
  final String thanks;
  const CopyMotivate({
    required this.title,
    required this.hints,
    required this.send,
    required this.sent,
    required this.cancel,
    required this.from,
    required this.thanks,
  });
}

class CopyAchievements {
  final String count;
  final String comingSoon;
  final String nearly;
  final String notYet;
  final String secretName;
  final String secretBody;
  final String won;
  final String unlockAll;
  final CopyAchievementsN00b n00b;
  final CopyAchievementsGainz gainz;
  final CopyAchievementsDiverseGainz diverseGainz;
  final CopyAchievementsBucketGainz bucketGainz;
  final CopyAchievementsStreaker streaker;
  final CopyAchievementsKilostreaker kilostreaker;
  final CopyAchievementsMegastreaker megastreaker;
  final CopyAchievementsGigastreaker gigastreaker;
  final CopyAchievementsMoon moon;
  final CopyAchievementsDeciwerkout deciwerkout;
  final CopyAchievementsToeWorkout toeWorkout;
  final CopyAchievementsBodyTemperature bodyTemperature;
  final CopyAchievementsNice nice;
  final CopyAchievementsLifer lifer;
  final CopyAchievementsReadyPlayer2 readyPlayer2;
  final CopyAchievementsSquadGoals squadGoals;
  final CopyAchievementsInfluencer influencer;
  final CopyAchievementsDatAss datAss;
  final CopyAchievementsCurlsForDaBoys curlsForDaBoys;
  final CopyAchievementsFirst first;
  final CopyAchievementsBench1You bench1You;
  final CopyAchievementsSquat2You squat2You;
  final CopyAchievementsSquat1You squat1You;
  final CopyAchievementsDeadlift3You deadlift3You;
  final CopyAchievementsGoodAchievement goodAchievement;
  final CopyAchievementsQuiche quiche;
  final CopyAchievementsGoldStandard goldStandard;
  final CopyAchievementsMagicPudding magicPudding;
  final CopyAchievementsProdigalBro prodigalBro;
  final CopyAchievementsMoreIsMore moreIsMore;
  final CopyAchievementsBenchmaxxing benchmaxxing;
  final CopyAchievementsMotivationalTweaker motivationalTweaker;
  final CopyAchievementsNoLlmsAllowed noLlmsAllowed;
  final CopyAchievementsClout clout;
  final CopyAchievementsManyReleases manyReleases;
  final CopyAchievementsVibePeruser vibePeruser;
  final CopyAchievementsPicky picky;
  final CopyAchievementsNewYear newYear;
  final CopyAchievementsGymmas gymmas;
  final CopyAchievementsYapfessional yapfessional;
  final CopyAchievementsHugeBird hugeBird;
  final CopyAchievementsHugeOwl hugeOwl;
  final CopyAchievementsDaClub daClub;
  final CopyAchievementsInfiniteGrowth infiniteGrowth;
  final CopyAchievementsBestGymBros bestGymBros;
  final CopyAchievementsTourDeFrance tourDeFrance;
  final CopyAchievementsGrimSpotter grimSpotter;
  final CopyAchievementsWorkouts10 workouts10;
  final CopyAchievementsWorkouts50 workouts50;
  final CopyAchievementsWorkouts100 workouts100;
  final CopyAchievementsWorkouts250 workouts250;
  final CopyAchievementsStreak4 streak4;
  final CopyAchievementsStreak13 streak13;
  final CopyAchievementsStreak26 streak26;
  final CopyAchievementsStreak52 streak52;
  final CopyAchievementsMuscles4 muscles4;
  final CopyAchievementsLegs8 legs8;
  final CopyAchievementsSets1000 sets1000;
  final CopyAchievementsSets5000 sets5000;
  final CopyAchievementsLift25 lift25;
  final CopyAchievementsLift50 lift50;
  final CopyAchievementsLift100 lift100;
  final CopyAchievementsRecords3 records3;
  final CopyAchievementsDawn dawn;
  final CopyAchievementsNight night;
  final CopyAchievementsYapper yapper;
  final CopyAchievementsBro25 bro25;
  final CopyAchievementsRack4 rack4;
  final CopyAchievementsComeback comeback;
  final CopyAchievementsChristmas christmas;
  final CopyAchievementsTwoADay twoADay;
  final CopyAchievementsMovedIn movedIn;
  final CopyAchievementsWorkouts69 workouts69;
  const CopyAchievements({
    required this.count,
    required this.comingSoon,
    required this.nearly,
    required this.notYet,
    required this.secretName,
    required this.secretBody,
    required this.won,
    required this.unlockAll,
    required this.n00b,
    required this.gainz,
    required this.diverseGainz,
    required this.bucketGainz,
    required this.streaker,
    required this.kilostreaker,
    required this.megastreaker,
    required this.gigastreaker,
    required this.moon,
    required this.deciwerkout,
    required this.toeWorkout,
    required this.bodyTemperature,
    required this.nice,
    required this.lifer,
    required this.readyPlayer2,
    required this.squadGoals,
    required this.influencer,
    required this.datAss,
    required this.curlsForDaBoys,
    required this.first,
    required this.bench1You,
    required this.squat2You,
    required this.squat1You,
    required this.deadlift3You,
    required this.goodAchievement,
    required this.quiche,
    required this.goldStandard,
    required this.magicPudding,
    required this.prodigalBro,
    required this.moreIsMore,
    required this.benchmaxxing,
    required this.motivationalTweaker,
    required this.noLlmsAllowed,
    required this.clout,
    required this.manyReleases,
    required this.vibePeruser,
    required this.picky,
    required this.newYear,
    required this.gymmas,
    required this.yapfessional,
    required this.hugeBird,
    required this.hugeOwl,
    required this.daClub,
    required this.infiniteGrowth,
    required this.bestGymBros,
    required this.tourDeFrance,
    required this.grimSpotter,
    required this.workouts10,
    required this.workouts50,
    required this.workouts100,
    required this.workouts250,
    required this.streak4,
    required this.streak13,
    required this.streak26,
    required this.streak52,
    required this.muscles4,
    required this.legs8,
    required this.sets1000,
    required this.sets5000,
    required this.lift25,
    required this.lift50,
    required this.lift100,
    required this.records3,
    required this.dawn,
    required this.night,
    required this.yapper,
    required this.bro25,
    required this.rack4,
    required this.comeback,
    required this.christmas,
    required this.twoADay,
    required this.movedIn,
    required this.workouts69,
  });
}

class CopyAchievementsWorkouts69 {
  final String name;
  final String body;
  const CopyAchievementsWorkouts69({required this.name, required this.body});
}

class CopyAchievementsMovedIn {
  final String name;
  final String body;
  const CopyAchievementsMovedIn({required this.name, required this.body});
}

class CopyAchievementsTwoADay {
  final String name;
  final String body;
  const CopyAchievementsTwoADay({required this.name, required this.body});
}

class CopyAchievementsChristmas {
  final String name;
  final String body;
  const CopyAchievementsChristmas({required this.name, required this.body});
}

class CopyAchievementsComeback {
  final String name;
  final String body;
  const CopyAchievementsComeback({required this.name, required this.body});
}

class CopyAchievementsRack4 {
  final String name;
  final String body;
  const CopyAchievementsRack4({required this.name, required this.body});
}

class CopyAchievementsBro25 {
  final String name;
  final String body;
  const CopyAchievementsBro25({required this.name, required this.body});
}

class CopyAchievementsYapper {
  final String name;
  final String body;
  const CopyAchievementsYapper({required this.name, required this.body});
}

class CopyAchievementsNight {
  final String name;
  final String body;
  const CopyAchievementsNight({required this.name, required this.body});
}

class CopyAchievementsDawn {
  final String name;
  final String body;
  const CopyAchievementsDawn({required this.name, required this.body});
}

class CopyAchievementsRecords3 {
  final String name;
  final String body;
  const CopyAchievementsRecords3({required this.name, required this.body});
}

class CopyAchievementsLift100 {
  final String name;
  final String body;
  const CopyAchievementsLift100({required this.name, required this.body});
}

class CopyAchievementsLift50 {
  final String name;
  final String body;
  const CopyAchievementsLift50({required this.name, required this.body});
}

class CopyAchievementsLift25 {
  final String name;
  final String body;
  const CopyAchievementsLift25({required this.name, required this.body});
}

class CopyAchievementsSets5000 {
  final String name;
  final String body;
  const CopyAchievementsSets5000({required this.name, required this.body});
}

class CopyAchievementsSets1000 {
  final String name;
  final String body;
  const CopyAchievementsSets1000({required this.name, required this.body});
}

class CopyAchievementsLegs8 {
  final String name;
  final String body;
  const CopyAchievementsLegs8({required this.name, required this.body});
}

class CopyAchievementsMuscles4 {
  final String name;
  final String body;
  const CopyAchievementsMuscles4({required this.name, required this.body});
}

class CopyAchievementsStreak52 {
  final String name;
  final String body;
  const CopyAchievementsStreak52({required this.name, required this.body});
}

class CopyAchievementsStreak26 {
  final String name;
  final String body;
  const CopyAchievementsStreak26({required this.name, required this.body});
}

class CopyAchievementsStreak13 {
  final String name;
  final String body;
  const CopyAchievementsStreak13({required this.name, required this.body});
}

class CopyAchievementsStreak4 {
  final String name;
  final String body;
  const CopyAchievementsStreak4({required this.name, required this.body});
}

class CopyAchievementsWorkouts250 {
  final String name;
  final String body;
  const CopyAchievementsWorkouts250({required this.name, required this.body});
}

class CopyAchievementsWorkouts100 {
  final String name;
  final String body;
  const CopyAchievementsWorkouts100({required this.name, required this.body});
}

class CopyAchievementsWorkouts50 {
  final String name;
  final String body;
  const CopyAchievementsWorkouts50({required this.name, required this.body});
}

class CopyAchievementsWorkouts10 {
  final String name;
  final String body;
  const CopyAchievementsWorkouts10({required this.name, required this.body});
}

class CopyAchievementsGrimSpotter {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGrimSpotter({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsTourDeFrance {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsTourDeFrance({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsBestGymBros {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsBestGymBros({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsInfiniteGrowth {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsInfiniteGrowth({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsDaClub {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsDaClub({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsHugeOwl {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsHugeOwl({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsHugeBird {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsHugeBird({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsYapfessional {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsYapfessional({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsGymmas {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGymmas({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsNewYear {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsNewYear({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsPicky {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsPicky({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsVibePeruser {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsVibePeruser({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsManyReleases {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsManyReleases({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsClout {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsClout({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsNoLlmsAllowed {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsNoLlmsAllowed({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsMotivationalTweaker {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsMotivationalTweaker({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsBenchmaxxing {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsBenchmaxxing({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsMoreIsMore {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsMoreIsMore({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsProdigalBro {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsProdigalBro({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsMagicPudding {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsMagicPudding({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsGoldStandard {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGoldStandard({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsQuiche {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsQuiche({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsGoodAchievement {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGoodAchievement({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsDeadlift3You {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsDeadlift3You({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsSquat1You {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsSquat1You({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsSquat2You {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsSquat2You({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsBench1You {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsBench1You({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsFirst {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsFirst({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsCurlsForDaBoys {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsCurlsForDaBoys({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsDatAss {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsDatAss({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsInfluencer {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsInfluencer({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsSquadGoals {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsSquadGoals({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsReadyPlayer2 {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsReadyPlayer2({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsLifer {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsLifer({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsNice {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsNice({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsBodyTemperature {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsBodyTemperature({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsToeWorkout {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsToeWorkout({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsDeciwerkout {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsDeciwerkout({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsMoon {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsMoon({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsGigastreaker {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGigastreaker({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsMegastreaker {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsMegastreaker({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsKilostreaker {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsKilostreaker({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsStreaker {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsStreaker({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsBucketGainz {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsBucketGainz({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsDiverseGainz {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsDiverseGainz({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsGainz {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsGainz({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyAchievementsN00b {
  final String name;
  final String body;
  final String said;
  const CopyAchievementsN00b({
    required this.name,
    required this.body,
    required this.said,
  });
}

class CopyGymBro {
  final String liftingSince;
  final String notifyOn;
  final String notifyOff;
  final String training;
  final String totalTime;
  final String motivate;
  final String huger;
  final String hugerSinceStart;
  final String streakBig;
  final String workoutDone;
  final String workoutsDone;
  final String setDone;
  final String setsDone;
  final String dayThisMonth;
  final String daysThisMonth;
  final String gymStreak;
  final String muscleStreak;
  final String weeks;
  final String none;
  final String achievement;
  final String achievements;
  final String lift;
  final String ago;
  final String atStart;
  final String max;
  final String change;
  final String unitReps;
  final String unitSeconds;
  final String unitMetres;
  final String liftsNone;
  final String liftsNoneOwn;
  final String youAnd;
  final String you;
  final String setsIn;
  final String setsInOne;
  final String togetherNone;
  final String moreYap;
  final String lessYap;
  final String restKeyBefore;
  final String restKeyPlanned;
  final String restKeyBetween;
  final String restKeyYapping;
  final String youAlone;
  final String youWith;
  final String nameAlone;
  final String nameWith;
  final String pureChat;
  final String better;
  final String alone;
  final String together;
  final String repsDone;
  final String setsAWorkout;
  final String recordsInTen;
  final String compareNone;
  final String failed;
  final String failedOwn;
  final String editProfile;
  const CopyGymBro({
    required this.liftingSince,
    required this.notifyOn,
    required this.notifyOff,
    required this.training,
    required this.totalTime,
    required this.motivate,
    required this.huger,
    required this.hugerSinceStart,
    required this.streakBig,
    required this.workoutDone,
    required this.workoutsDone,
    required this.setDone,
    required this.setsDone,
    required this.dayThisMonth,
    required this.daysThisMonth,
    required this.gymStreak,
    required this.muscleStreak,
    required this.weeks,
    required this.none,
    required this.achievement,
    required this.achievements,
    required this.lift,
    required this.ago,
    required this.atStart,
    required this.max,
    required this.change,
    required this.unitReps,
    required this.unitSeconds,
    required this.unitMetres,
    required this.liftsNone,
    required this.liftsNoneOwn,
    required this.youAnd,
    required this.you,
    required this.setsIn,
    required this.setsInOne,
    required this.togetherNone,
    required this.moreYap,
    required this.lessYap,
    required this.restKeyBefore,
    required this.restKeyPlanned,
    required this.restKeyBetween,
    required this.restKeyYapping,
    required this.youAlone,
    required this.youWith,
    required this.nameAlone,
    required this.nameWith,
    required this.pureChat,
    required this.better,
    required this.alone,
    required this.together,
    required this.repsDone,
    required this.setsAWorkout,
    required this.recordsInTen,
    required this.compareNone,
    required this.failed,
    required this.failedOwn,
    required this.editProfile,
  });
}

class CopyMultiplayer {
  final String updateFirst;
  final String title;
  final String scan;
  final String scanPrompt;
  final String scanCancel;
  final String shareLink;
  final String shareText;
  final String twoGroups;
  final String leave;
  final String leaveTitle;
  final String leaveBody;
  final String leaveConfirm;
  final String leaveCancel;
  final String friends;
  final String friendsEmpty;
  final String togetherTitle;
  final String ask;
  final String pending;
  final String recently;
  final String today;
  final String yesterday;
  final String daysAgo;
  final String weeksAgo;
  final String monthsAgo;
  final String yourCode;
  final String removeFriend;
  final String removeTitle;
  final String removeBody;
  final String removeConfirm;
  final String removeCancel;
  final String suggestWorkout;
  final String leaderboard;
  const CopyMultiplayer({
    required this.updateFirst,
    required this.title,
    required this.scan,
    required this.scanPrompt,
    required this.scanCancel,
    required this.shareLink,
    required this.shareText,
    required this.twoGroups,
    required this.leave,
    required this.leaveTitle,
    required this.leaveBody,
    required this.leaveConfirm,
    required this.leaveCancel,
    required this.friends,
    required this.friendsEmpty,
    required this.togetherTitle,
    required this.ask,
    required this.pending,
    required this.recently,
    required this.today,
    required this.yesterday,
    required this.daysAgo,
    required this.weeksAgo,
    required this.monthsAgo,
    required this.yourCode,
    required this.removeFriend,
    required this.removeTitle,
    required this.removeBody,
    required this.removeConfirm,
    required this.removeCancel,
    required this.suggestWorkout,
    required this.leaderboard,
  });
}

class CopyPush {
  final String expired;
  final String ok;
  const CopyPush({required this.expired, required this.ok});
}

class CopyJoinRequest {
  final String wants;
  final String someone;
  final String decline;
  final String accept;
  final String expired;
  const CopyJoinRequest({
    required this.wants,
    required this.someone,
    required this.decline,
    required this.accept,
    required this.expired,
  });
}

class CopyHeartRate {
  final String title;
  final String bpm;
  final String resting;
  final String latest;
  const CopyHeartRate({
    required this.title,
    required this.bpm,
    required this.resting,
    required this.latest,
  });
}

class CopyExercisePicker {
  final String searchHint;
  final String all;
  final String empty;
  final String title;
  final String addOne;
  final String addMany;
  final String discardTitle;
  final String discardBody;
  final String discardConfirm;
  final String discardCancel;
  final String yours;
  final String everything;
  final String showAll;
  final String moreWays;
  final String moreWaysOne;
  final String sameIdea;
  final String inWorkout;
  final String nothingCalled;
  final String nothingFiltered;
  final String nearest;
  final String clear;
  final String make;
  const CopyExercisePicker({
    required this.searchHint,
    required this.all,
    required this.empty,
    required this.title,
    required this.addOne,
    required this.addMany,
    required this.discardTitle,
    required this.discardBody,
    required this.discardConfirm,
    required this.discardCancel,
    required this.yours,
    required this.everything,
    required this.showAll,
    required this.moreWays,
    required this.moreWaysOne,
    required this.sameIdea,
    required this.inWorkout,
    required this.nothingCalled,
    required this.nothingFiltered,
    required this.nearest,
    required this.clear,
    required this.make,
  });
}

class CopyMatchProgram {
  final String title;
  final String body;
  final String no;
  final String yes;
  const CopyMatchProgram({
    required this.title,
    required this.body,
    required this.no,
    required this.yes,
  });
}

class CopySaveWorkout {
  final String title;
  final String ratingTitle;
  final String latestWeight;
  final String latestWeightAdd;
  final String rating1Face;
  final String rating1;
  final String rating2Face;
  final String rating2;
  final String rating3Face;
  final String rating3;
  final String rating4Face;
  final String rating4;
  final String rating5Face;
  final String rating5;
  final String noteTitle;
  final String noteHint;
  final String save;
  final String discard;
  const CopySaveWorkout({
    required this.title,
    required this.ratingTitle,
    required this.latestWeight,
    required this.latestWeightAdd,
    required this.rating1Face,
    required this.rating1,
    required this.rating2Face,
    required this.rating2,
    required this.rating3Face,
    required this.rating3,
    required this.rating4Face,
    required this.rating4,
    required this.rating5Face,
    required this.rating5,
    required this.noteTitle,
    required this.noteHint,
    required this.save,
    required this.discard,
  });
}

class CopySortLifts {
  final String title;
  final String intro;
  final String aiHint;
  final String none;
  final String guessed;
  final String maybeHeading;
  final String isMine;
  final String keep;
  final String keepSub;
  final String confirmTitle;
  final String confirmBody;
  final String confirm;
  final String cancel;
  final String moved;
  final String failed;
  const CopySortLifts({
    required this.title,
    required this.intro,
    required this.aiHint,
    required this.none,
    required this.guessed,
    required this.maybeHeading,
    required this.isMine,
    required this.keep,
    required this.keepSub,
    required this.confirmTitle,
    required this.confirmBody,
    required this.confirm,
    required this.cancel,
    required this.moved,
    required this.failed,
  });
}

class CopyYourData {
  final String title;
  final String exportButton;
  final String exportAbout;
  final String exportGo;
  final String exporting;
  final String exported;
  final String saved;
  final String importButton;
  final String importing;
  final String imported;
  final String otherTitle;
  final String otherTitleNoName;
  final String otherBody;
  final String otherAdd;
  final String otherCancel;
  final String exportFailed;
  final String importFailed;
  final String otherShareBefore;
  final String otherShareApp;
  final String otherShareAfter;
  final String supported;
  final List<String> supportedApps;
  final String sortRow;
  final String sortRowSub;
  const CopyYourData({
    required this.title,
    required this.exportButton,
    required this.exportAbout,
    required this.exportGo,
    required this.exporting,
    required this.exported,
    required this.saved,
    required this.importButton,
    required this.importing,
    required this.imported,
    required this.otherTitle,
    required this.otherTitleNoName,
    required this.otherBody,
    required this.otherAdd,
    required this.otherCancel,
    required this.exportFailed,
    required this.importFailed,
    required this.otherShareBefore,
    required this.otherShareApp,
    required this.otherShareAfter,
    required this.supported,
    required this.supportedApps,
    required this.sortRow,
    required this.sortRowSub,
  });
}

class CopyExercise {
  final String peakMax;
  final String heaviestSet;
  final String mostReps;
  final String biggestSession;
  final String longestBreak;
  final String breakDays;
  final String pace;
  final String perWeek;
  final String lastTrained;
  final String today;
  final String yesterday;
  final String daysAgo;
  final String gain;
  final String gainSince;
  final String noneInSpan;
  final String noneHere;
  final String empty;
  final String estimatedMax;
  final String heaviestLastTime;
  final String legendMax;
  final String legendHeaviest;
  final String legendReps;
  final String reps;
  final String sessions;
  final String totalSets;
  final String volume;
  final String sessionLine;
  const CopyExercise({
    required this.peakMax,
    required this.heaviestSet,
    required this.mostReps,
    required this.biggestSession,
    required this.longestBreak,
    required this.breakDays,
    required this.pace,
    required this.perWeek,
    required this.lastTrained,
    required this.today,
    required this.yesterday,
    required this.daysAgo,
    required this.gain,
    required this.gainSince,
    required this.noneInSpan,
    required this.noneHere,
    required this.empty,
    required this.estimatedMax,
    required this.heaviestLastTime,
    required this.legendMax,
    required this.legendHeaviest,
    required this.legendReps,
    required this.reps,
    required this.sessions,
    required this.totalSets,
    required this.volume,
    required this.sessionLine,
  });
}

class CopyPlan {
  final String drops;
  final String calibration;
  final String estimate;
  final String ramp;
  final CopyPlanReasons reasons;
  final CopyPlanVersus versus;
  final CopyPlanOverride override;
  const CopyPlan({
    required this.drops,
    required this.calibration,
    required this.estimate,
    required this.ramp,
    required this.reasons,
    required this.versus,
    required this.override,
  });
}

class CopyPlanOverride {
  final String body;
  final String weight;
  final String reps;
  final String sets;
  final String setsAuto;
  final String save;
  final String remove;
  final String custom;
  const CopyPlanOverride({
    required this.body,
    required this.weight,
    required this.reps,
    required this.sets,
    required this.setsAuto,
    required this.save,
    required this.remove,
    required this.custom,
  });
}

class CopyPlanVersus {
  final String deltaRep;
  final String deltaReps;
  final String deltaSame;
  final String weightUp;
  final String weightDown;
  final String repsUpOne;
  final String repsUp;
  final String repsDownOne;
  final String repsDown;
  final String same;
  final String hit;
  final String missed;
  final String stoppedEarly;
  final String rushed;
  final String sets;
  final String timeOff;
  final String saidEasy;
  final String saidHard;
  const CopyPlanVersus({
    required this.deltaRep,
    required this.deltaReps,
    required this.deltaSame,
    required this.weightUp,
    required this.weightDown,
    required this.repsUpOne,
    required this.repsUp,
    required this.repsDownOne,
    required this.repsDown,
    required this.same,
    required this.hit,
    required this.missed,
    required this.stoppedEarly,
    required this.rushed,
    required this.sets,
    required this.timeOff,
    required this.saidEasy,
    required this.saidHard,
  });
}

class CopyPlanReasons {
  final String maxUp;
  final String maxFromMiss;
  final String held;
  final String heldRushed;
  final String heldStoppedEarly;
  final String timeOff;
  final String firstTime;
  final String firstTimeBodyweight;
  final String userSet;
  final String rule;
  final String deload;
  final String cycleStep;
  final String fallback;
  const CopyPlanReasons({
    required this.maxUp,
    required this.maxFromMiss,
    required this.held,
    required this.heldRushed,
    required this.heldStoppedEarly,
    required this.timeOff,
    required this.firstTime,
    required this.firstTimeBodyweight,
    required this.userSet,
    required this.rule,
    required this.deload,
    required this.cycleStep,
    required this.fallback,
  });
}

class CopyWorkout {
  final String start;
  final String done;
  final String ready;
  final String lifting;
  final String getReady;
  final String paceGo;
  final String paceLast;
  final String howMany;
  final String howManyLess;
  final String howManyMore;
  final CopyWorkoutCircleSaid circleSaid;
  final String yapping;
  final String resting;
  final String allDone;
  final String choosing;
  final String endWorkout;
  final String discardWorkout;
  final String discardTitle;
  final String discardBody;
  final String discardConfirm;
  final String discardCancel;
  final String setLine;
  final String warmupLine;
  final String warmShort;
  final String countShort;
  final String maxReps;
  final String maxShort;
  final String warmupLabel;
  final String workingLabel;
  final String dropLabel;
  final String miniLabel;
  final String topLine;
  final String backoffLine;
  final String dropLine;
  final String miniLine;
  final String amrapLine;
  final String amrapLineMany;
  final String eachSide;
  final String paceLine;
  final String everyLine;
  final String stylePulse;
  final String styleOneAndQuarter;
  final String supersetLabel;
  final String circuitLabel;
  final String upNext;
  final String skipWarmups;
  final String firstTimeTitle;
  final String firstTimeTest;
  final String firstTimeStatus;
  final String watchFirstTimeStatus;
  final String nextTime;
  final String afterMissLighter;
  final String afterMissRest;
  final String afterMissBoth;
  final String quickQuestion;
  final String quickEasy;
  final String quickPerfect;
  final String quickHard;
  final String quickEasySpoken;
  final String quickPerfectSpoken;
  final String quickHardSpoken;
  final String quickSkip;
  final String watchEachSide;
  final String watchNext;
  final String watchMinLeft;
  final String watchUnderAMin;
  final String watchMinOver;
  final String watchRestUntil;
  final String emptyBar;
  final String fixedBar;
  final CopyWorkoutHints hints;
  const CopyWorkout({
    required this.start,
    required this.done,
    required this.ready,
    required this.lifting,
    required this.getReady,
    required this.paceGo,
    required this.paceLast,
    required this.howMany,
    required this.howManyLess,
    required this.howManyMore,
    required this.circleSaid,
    required this.yapping,
    required this.resting,
    required this.allDone,
    required this.choosing,
    required this.endWorkout,
    required this.discardWorkout,
    required this.discardTitle,
    required this.discardBody,
    required this.discardConfirm,
    required this.discardCancel,
    required this.setLine,
    required this.warmupLine,
    required this.warmShort,
    required this.countShort,
    required this.maxReps,
    required this.maxShort,
    required this.warmupLabel,
    required this.workingLabel,
    required this.dropLabel,
    required this.miniLabel,
    required this.topLine,
    required this.backoffLine,
    required this.dropLine,
    required this.miniLine,
    required this.amrapLine,
    required this.amrapLineMany,
    required this.eachSide,
    required this.paceLine,
    required this.everyLine,
    required this.stylePulse,
    required this.styleOneAndQuarter,
    required this.supersetLabel,
    required this.circuitLabel,
    required this.upNext,
    required this.skipWarmups,
    required this.firstTimeTitle,
    required this.firstTimeTest,
    required this.firstTimeStatus,
    required this.watchFirstTimeStatus,
    required this.nextTime,
    required this.afterMissLighter,
    required this.afterMissRest,
    required this.afterMissBoth,
    required this.quickQuestion,
    required this.quickEasy,
    required this.quickPerfect,
    required this.quickHard,
    required this.quickEasySpoken,
    required this.quickPerfectSpoken,
    required this.quickHardSpoken,
    required this.quickSkip,
    required this.watchEachSide,
    required this.watchNext,
    required this.watchMinLeft,
    required this.watchUnderAMin,
    required this.watchMinOver,
    required this.watchRestUntil,
    required this.emptyBar,
    required this.fixedBar,
    required this.hints,
  });
}

class CopyWorkoutHints {
  final String ready;
  final String lifting;
  final String resting;
  final String yapping;
  final String allDone;
  final String answer;
  const CopyWorkoutHints({
    required this.ready,
    required this.lifting,
    required this.resting,
    required this.yapping,
    required this.allDone,
    required this.answer,
  });
}

class CopyWorkoutCircleSaid {
  final String line;
  final String pending;
  final String next;
  final String lifting;
  final String done;
  final String zero;
  final String skipped;
  const CopyWorkoutCircleSaid({
    required this.line,
    required this.pending,
    required this.next,
    required this.lifting,
    required this.done,
    required this.zero,
    required this.skipped,
  });
}

class CopyNewPasskeyAlert {
  final String body;
  final String add;
  const CopyNewPasskeyAlert({required this.body, required this.add});
}

class CopyRecoveryAlert {
  final String body;
  final String deny;
  const CopyRecoveryAlert({required this.body, required this.deny});
}

class CopyHeartZones {
  final String title;
  const CopyHeartZones({required this.title});
}

class CopyBuildInfo {
  final String title;
  final String app;
  final String device;
  final String watch;
  final String gitHash;
  final String androidVersion;
  final String securityPatch;
  final String iosVersion;
  final String clockDelta;
  final String roundTrip;
  final String watchInstalled;
  final String watchVersion;
  final String watchUnheard;
  final String copy;
  final String copied;
  const CopyBuildInfo({
    required this.title,
    required this.app,
    required this.device,
    required this.watch,
    required this.gitHash,
    required this.androidVersion,
    required this.securityPatch,
    required this.iosVersion,
    required this.clockDelta,
    required this.roundTrip,
    required this.watchInstalled,
    required this.watchVersion,
    required this.watchUnheard,
    required this.copy,
    required this.copied,
  });
}

class CopyLogs {
  final String title;
  final String copy;
  final String share;
  final String clear;
  final String keep;
  final String search;
  final CopyLogsLevels levels;
  final String today;
  final String yesterday;
  final String nothingToShare;
  final String copied;
  final String clearTitle;
  final String clearBody;
  final String empty;
  const CopyLogs({
    required this.title,
    required this.copy,
    required this.share,
    required this.clear,
    required this.keep,
    required this.search,
    required this.levels,
    required this.today,
    required this.yesterday,
    required this.nothingToShare,
    required this.copied,
    required this.clearTitle,
    required this.clearBody,
    required this.empty,
  });
}

class CopyLogsLevels {
  final String all;
  final String info;
  final String warn;
  final String error;
  const CopyLogsLevels({
    required this.all,
    required this.info,
    required this.warn,
    required this.error,
  });
}

class CopyErrors {
  final String offline;
  final String broken;
  final String phone;
  final String refused;
  final String gone;
  final String tooMany;
  final String signedOut;
  final String ownInvite;
  final String notTrainedTogether;
  final String notLetIn;
  final String alreadyAsked;
  final String askedRecently;
  final String tooManyReports;
  final String tooManyQuotes;
  final String notTraining;
  final String motivatedRecently;
  final String accountChanged;
  final String importOtherAccount;
  final String importTooBig;
  final String fileNotOurs;
  final String fileOld;
  final String fileDamaged;
  const CopyErrors({
    required this.offline,
    required this.broken,
    required this.phone,
    required this.refused,
    required this.gone,
    required this.tooMany,
    required this.signedOut,
    required this.ownInvite,
    required this.notTrainedTogether,
    required this.notLetIn,
    required this.alreadyAsked,
    required this.askedRecently,
    required this.tooManyReports,
    required this.tooManyQuotes,
    required this.notTraining,
    required this.motivatedRecently,
    required this.accountChanged,
    required this.importOtherAccount,
    required this.importTooBig,
    required this.fileNotOurs,
    required this.fileOld,
    required this.fileDamaged,
  });
}

class CopyPasskeyErrors {
  final String unknown;
  final String notApproved;
  final String notVerified;
  final String alreadyHeld;
  final String promptTimedOut;
  final String wrongAccount;
  final String cancelled;
  final String noneFound;
  final String alreadyRegistered;
  final String notSupported;
  final String googleSignIn;
  final String syncUnavailable;
  final String last;
  final String failed;
  const CopyPasskeyErrors({
    required this.unknown,
    required this.notApproved,
    required this.notVerified,
    required this.alreadyHeld,
    required this.promptTimedOut,
    required this.wrongAccount,
    required this.cancelled,
    required this.noneFound,
    required this.alreadyRegistered,
    required this.notSupported,
    required this.googleSignIn,
    required this.syncUnavailable,
    required this.last,
    required this.failed,
  });
}

class CopyLostPasskey {
  final String button;
  final String title;
  final String body;
  final String recoverButton;
  const CopyLostPasskey({
    required this.button,
    required this.title,
    required this.body,
    required this.recoverButton,
  });
}

class CopySoundsItem {
  final String id;
  final String name;
  const CopySoundsItem({required this.id, required this.name});
}

class CopyTapFeelsItem {
  final String id;
  final String name;
  const CopyTapFeelsItem({required this.id, required this.name});
}

class CopyOnboarding {
  final String next;
  final String back;
  final String profileFailed;
  final CopyOnboardingMarker marker;
  final CopyOnboardingUnit unit;
  final CopyOnboardingFigure figure;
  final CopyOnboardingWeight weight;
  final CopyOnboardingBot bot;
  final CopyOnboardingTemplates templates;
  const CopyOnboarding({
    required this.next,
    required this.back,
    required this.profileFailed,
    required this.marker,
    required this.unit,
    required this.figure,
    required this.weight,
    required this.bot,
    required this.templates,
  });
}

class CopyOnboardingTemplates {
  final String title;
  final String body;
  final String noneSelected;
  final String finish;
  const CopyOnboardingTemplates({
    required this.title,
    required this.body,
    required this.noneSelected,
    required this.finish,
  });
}

class CopyOnboardingBot {
  final String title;
  final String body;
  final String addToClaude;
  final String claudeFree;
  final String connected;
  final String askIntro;
  final String askQuote;
  final String askQuoteEquipment;
  final String askCopy;
  final List<String> askGoals;
  final List<String> askEquipment;
  final String askExample;
  final String askAfter;
  final String talked;
  final String built;
  final String builtSomeone;
  final String otherAi;
  final String otherAiNote;
  final String otherAiCopied;
  final String waiting;
  final String skip;
  final String done;
  final String doneAfter;
  final String finish;
  const CopyOnboardingBot({
    required this.title,
    required this.body,
    required this.addToClaude,
    required this.claudeFree,
    required this.connected,
    required this.askIntro,
    required this.askQuote,
    required this.askQuoteEquipment,
    required this.askCopy,
    required this.askGoals,
    required this.askEquipment,
    required this.askExample,
    required this.askAfter,
    required this.talked,
    required this.built,
    required this.builtSomeone,
    required this.otherAi,
    required this.otherAiNote,
    required this.otherAiCopied,
    required this.waiting,
    required this.skip,
    required this.done,
    required this.doneAfter,
    required this.finish,
  });
}

class CopyOnboardingWeight {
  final String title;
  final String body;
  final String field;
  final String fromHealth;
  final String note;
  final String failed;
  const CopyOnboardingWeight({
    required this.title,
    required this.body,
    required this.field,
    required this.fromHealth,
    required this.note,
    required this.failed,
  });
}

class CopyOnboardingFigure {
  final String title;
  final String body;
  const CopyOnboardingFigure({required this.title, required this.body});
}

class CopyOnboardingUnit {
  final String title;
  final String body;
  final String pounds;
  final String poundsBody;
  final String kilograms;
  final String kilogramsBody;
  const CopyOnboardingUnit({
    required this.title,
    required this.body,
    required this.pounds,
    required this.poundsBody,
    required this.kilograms,
    required this.kilogramsBody,
  });
}

class CopyOnboardingMarker {
  final String title;
  final String body;
  final String refresh;
  const CopyOnboardingMarker({
    required this.title,
    required this.body,
    required this.refresh,
  });
}

class CopyPermissions {
  final String title;
  final String button;
  final String heading;
  final String notifications;
  final String notificationsSub;
  final String liveUpdates;
  final String liveUpdatesSub;
  final String exactAlarms;
  final String exactAlarmsSub;
  final String health;
  final String healthSub;
  final String on;
  final String off;
  final String missing;
  final String workoutNotice;
  final String workoutNoticeFix;
  final String workoutNoticeDismiss;
  const CopyPermissions({
    required this.title,
    required this.button,
    required this.heading,
    required this.notifications,
    required this.notificationsSub,
    required this.liveUpdates,
    required this.liveUpdatesSub,
    required this.exactAlarms,
    required this.exactAlarmsSub,
    required this.health,
    required this.healthSub,
    required this.on,
    required this.off,
    required this.missing,
    required this.workoutNotice,
    required this.workoutNoticeFix,
    required this.workoutNoticeDismiss,
  });
}

class CopyLogin {
  final String newUserTab;
  final String signInTab;
  final String usernamePrompt;
  final List<String> usernameExamplesReal;
  final List<String> usernameExamplesSilly;
  final String usernameRequired;
  final String createAccount;
  final String signInBlurb;
  final String signIn;
  final String usernameTaken;
  final String badUsername;
  final String firstPasskeyName;
  final String timedOut;
  final String devLoginHeading;
  final String devUsername;
  final String devLogin;
  const CopyLogin({
    required this.newUserTab,
    required this.signInTab,
    required this.usernamePrompt,
    required this.usernameExamplesReal,
    required this.usernameExamplesSilly,
    required this.usernameRequired,
    required this.createAccount,
    required this.signInBlurb,
    required this.signIn,
    required this.usernameTaken,
    required this.badUsername,
    required this.firstPasskeyName,
    required this.timedOut,
    required this.devLoginHeading,
    required this.devUsername,
    required this.devLogin,
  });
}

class CopyRotation {
  final String restedOne;
  final String restedTwo;
  final String behind;
  final String and;
  final String recovering;
  final String fallback;
  final String firstLift;
  final String inOrder;
  final String scheduledToday;
  final String scheduledTomorrow;
  final String scheduledIn;
  final String overlap;
  final String adds;
  const CopyRotation({
    required this.restedOne,
    required this.restedTwo,
    required this.behind,
    required this.and,
    required this.recovering,
    required this.fallback,
    required this.firstLift,
    required this.inOrder,
    required this.scheduledToday,
    required this.scheduledTomorrow,
    required this.scheduledIn,
    required this.overlap,
    required this.adds,
  });
}

class CopyLibrary {
  final String newWorkout;
  final String addWorkout;
  final String fromLibrary;
  final String sheetTitle;
  final String reservesHeading;
  final String favouriteHint;
  final String favourites;
  final String others;
  final String dropHere;
  final String rotationEmptyHome;
  final String addToPlan;
  final String plansHeading;
  final String planCurrent;
  final String usePlan;
  final String delete;
  final String cancel;
  final String loadingFailed;
  final String empty;
  const CopyLibrary({
    required this.newWorkout,
    required this.addWorkout,
    required this.fromLibrary,
    required this.sheetTitle,
    required this.reservesHeading,
    required this.favouriteHint,
    required this.favourites,
    required this.others,
    required this.dropHere,
    required this.rotationEmptyHome,
    required this.addToPlan,
    required this.plansHeading,
    required this.planCurrent,
    required this.usePlan,
    required this.delete,
    required this.cancel,
    required this.loadingFailed,
    required this.empty,
  });
}

class CopyWorkoutTutorial {
  final String workout;
  final String squatNote;
  final String today;
  final String todayButton;
  final CopyWorkoutTutorialLabels labels;
  final String start;
  final String finish;
  final String missed;
  final String missedAgain;
  final String clock;
  final String clocks;
  final String clocksButton;
  final String stopwatch;
  final String delete;
  final String note;
  final String noteText;
  final String submit;
  final String log;
  final String logged;
  final String loggedButton;
  final String motivation;
  final String motivationButton;
  final String multiplayer;
  final String multiplayerButton;
  final String yapping;
  final String yappingButton;
  const CopyWorkoutTutorial({
    required this.workout,
    required this.squatNote,
    required this.today,
    required this.todayButton,
    required this.labels,
    required this.start,
    required this.finish,
    required this.missed,
    required this.missedAgain,
    required this.clock,
    required this.clocks,
    required this.clocksButton,
    required this.stopwatch,
    required this.delete,
    required this.note,
    required this.noteText,
    required this.submit,
    required this.log,
    required this.logged,
    required this.loggedButton,
    required this.motivation,
    required this.motivationButton,
    required this.multiplayer,
    required this.multiplayerButton,
    required this.yapping,
    required this.yappingButton,
  });
}

class CopyWorkoutTutorialLabels {
  final String advice;
  final String circles;
  final String info;
  final String edit;
  final String drag;
  const CopyWorkoutTutorialLabels({
    required this.advice,
    required this.circles,
    required this.info,
    required this.edit,
    required this.drag,
  });
}

class CopyTutorial {
  final String skip;
  final String next;
  final String previous;
  final String finish;
  final List<CopyTutorialStepsItem> steps;
  const CopyTutorial({
    required this.skip,
    required this.next,
    required this.previous,
    required this.finish,
    required this.steps,
  });
}

class CopyTutorialStepsItem {
  final String target;
  final String title;
  final String body;
  const CopyTutorialStepsItem({
    required this.target,
    required this.title,
    required this.body,
  });
}

class CopyLaunch {
  final String name;
  const CopyLaunch({required this.name});
}

const copy = Copy(
  launch: CopyLaunch(name: 'SCHLIFT'),
  tutorial: CopyTutorial(
    skip: 'Skip',
    next: 'Next',
    previous: 'Back',
    finish: 'Let\'s schlift',
    steps: [
      CopyTutorialStepsItem(
        target: 'home_volume',
        title: 'I\'ll tell you when and what to train',
        body:
            'Based on what your programme says. You can also see how hard you\'ve worked your muscles in case you can\'t just feel it.',
      ),
      CopyTutorialStepsItem(
        target: 'home_templates',
        title: 'Pick your workout',
        body:
            'The star is today\'s suggestion from your programme. You can ignore that though and just do butt again if you want.',
      ),
      CopyTutorialStepsItem(
        target: 'home_start',
        title: 'Start',
        body: 'Pressing Start is how you Start. Let\'s get schlifting!',
      ),
    ],
  ),
  workoutTutorial: CopyWorkoutTutorial(
    workout: 'Leg and back day',
    squatNote: 'You have gotten huge as bro.',
    today: 'This is the main screen for the workout.',
    todayButton: 'Lots of labels but I get it',
    labels: CopyWorkoutTutorialLabels(
      advice: 'Advice/feedback',
      circles: 'Circle = set\nNumber = reps\nFilled = done',
      info: 'Form',
      edit: 'Edit',
      drag: 'Rearrange',
    ),
    start:
        'This tracks the current set. Tap the circle to start lifting.\n\nDon\'t actually squat {weight}, this is just a demo.',
    finish:
        'Such a great tap. Good job. You would lift now if this were a real workout.\n\nTap again to show that you\'re finished lifting.',
    missed:
        'Great tapping skills, but bad squatting. You missed two reps.\n\nTap to record a missed rep.',
    missedAgain:
        'You can also record a missed rep here. It\'s not a big deal, but tap again to record your second missed rep.',
    clock:
        'It\'s really not a problem, but because you missed those reps you will rest more.\n\nClick the clock to check in with Father Time.',
    clocks:
        'Due to you missing those reps your workout will now take longer since we\'re resting more.',
    clocksButton:
        'I get it, you don\'t have to be mean about me missing those reps',
    stopwatch: 'You can also add timers and stopwatches. Add a stopwatch now.',
    delete:
        'You can use timers or stopwatches as you see fit, I\'m not going to tell you what to do.\n\nDelete it.',
    note: 'Make a note about how sad you are that you missed the squat reps.',
    noteText: 'I am sad that I missed the squat reps',
    submit: 'Submit your note. It\'s ok that you missed those reps.',
    log:
        'Check the history of what has happened during the workout here, including notes.',
    logged:
        'Here you can see evidence of the time that you missed those reps on the squat.',
    loggedButton: 'It\'s really not that big a deal that I missed those reps',
    motivation:
        'It might have helped you not miss those reps if you\'d read some motivation beforehand.',
    motivationButton: 'I\'d rather we stopped talking about it',
    multiplayer:
        'Having friends with you through this troubling time could also help. Add friends here.',
    multiplayerButton: 'This has gone too far',
    yapping:
        'Once your allocated rest time is over, you are considered to be yapping until you start lifting. Yapping is almost as bad as missing reps.',
    yappingButton:
        'I didn\'t even miss the reps for real, that was just a demo',
  ),
  library: CopyLibrary(
    newWorkout: 'New workout',
    addWorkout: 'Add workout',
    fromLibrary: 'From the library',
    sheetTitle: 'Your workouts',
    reservesHeading: 'Saved workouts',
    favouriteHint:
        'Everybody has favourites. The app chooses from those when deciding what to do next.',
    favourites: 'Favourites',
    others: 'The rest',
    dropHere: 'Drag a workout here',
    rotationEmptyHome: 'No favourites yet. The pencil lets you pick some.',
    addToPlan: 'Add to your favourites',
    plansHeading: 'Ready-made plans',
    planCurrent: 'Current',
    usePlan: 'Use',
    delete: 'Delete',
    cancel: 'Cancel',
    loadingFailed: 'Couldn\'t load the library. Check your connection.',
    empty: 'The library is empty. Someone deleted the internet.',
  ),
  rotation: CopyRotation(
    restedOne: '{muscles} this week, rested',
    restedTwo: '{muscles} this week, both rested',
    behind: '{muscles} this week',
    and: 'and',
    recovering: '{muscle} recovering ({hours}h)',
    fallback: 'Everything\'s recovering or done. This one\'s waited longest.',
    firstLift:
        'Every workout starts on something sore. First back: {muscle}, in {hours}h.',
    inOrder: 'Next in your programme\'s order',
    scheduledToday: 'On your programme for today',
    scheduledTomorrow: 'On your programme for tomorrow. Today\'s a rest day.',
    scheduledIn: 'On your programme in {days} days. Rest up.',
    overlap: '{a} and {b} share {shared} of {of} lifts.',
    adds: 'Trains {muscles}, which you don\'t have.',
  ),
  login: CopyLogin(
    newUserTab: 'New user',
    signInTab: 'Sign in',
    usernamePrompt: 'What should we call you',
    usernameExamplesReal: [
      'gertrude',
      'ethel',
      'mildred_parsons',
      'harold',
      'doris',
      'herbert_walsh',
      'agnes',
      'eugene',
      'bernice',
      'walter_pemberton',
      'myrtle',
      'clarence',
      'edna_hargrove',
      'norman',
      'gladys',
      'irving',
      'beatrice_cole',
      'earl',
      'wilma',
      'chester_dunn',
      'hazel',
      'lloyd',
      'dolores',
      'vernon_pike',
    ],
    usernameExamplesSilly: [
      'squat_master_9000',
      'bench_press_king',
      'iron_addict',
      'gains_goblin',
      'reps_for_jesus',
      'dorito_pump',
      'senior_minister_of_gains',
      'chicken_and_rice',
      'gluteus_maximus_prime',
      'anabolic_pigeon',
      'whey_too_much',
      'bicep_charles',
      'chuck_norris',
      'preworkout_heartbeat',
      'creatine_gremlin',
      'quadzilla_jr',
      'quadzilla_sr',
      'deltoid_dan',
      'shrugged_off',
      'gym_shark_bait',
      'tuna_shake',
      'failed_pr',
      'broccoli_boy',
      'deadlift_and_breakfast',
      'calf_raise_casualty',
      'leg_day_dodger',
      'protein_pancake',
      'rack_hogger',
      'grunts_on_sets',
      'mirror_flexer_3000',
      'the_spotter_who_lifted',
      'shaker_bottle_stench',
      'skipped_cardio',
      'pump_chaser',
      'wrist_wraps_for_fashion',
      'humble_plate_loader',
      'foam_roller_screamer',
      'lats_like_a_manta_ray',
      'crunch_time_carl',
      'bulking_since_2014',
      'rest_day_regular',
      'chalk_bandit',
      'plate_math_failure',
      'sweaty_bench_leaver',
      'forearm_farmer',
      'one_more_rep_ron',
      'smith_machine_curler',
    ],
    usernameRequired: 'you gotta pick a username',
    createAccount: 'Create account',
    signInBlurb: 'Use a passkey on your device to sign in securely.',
    signIn: 'Sign in',
    usernameTaken: 'Someone already has that name. Pick another.',
    badUsername:
        'That name won\'t work. No spaces, no odd characters, not too long.',
    firstPasskeyName: 'signup key',
    timedOut:
        'Sign in timed out. Be quicker, most likely something is cooked and you may have to use \'Lost your passkey\'',
    devLoginHeading: 'Dev name login',
    devUsername: 'Username',
    devLogin: 'Dev Login',
  ),
  permissions: CopyPermissions(
    title:
        'Studies show that people who give this app the permissions it needs get 23% more huge',
    button: 'Grant permissions',
    heading: 'Permissions',
    notifications: 'Notifications',
    notificationsSub: 'Your workout on the lock screen, and when rest is up',
    liveUpdates: 'Live updates',
    liveUpdatesSub: 'Your workout in the status bar',
    exactAlarms: 'Alarms & reminders',
    exactAlarmsSub: 'Rest alerts on time while the phone sleeps',
    health: 'Health',
    healthSub: 'Workouts and heart rate',
    on: 'On',
    off: 'Off, tap to turn on',
    missing: '{count} missing',
    workoutNotice:
        'Notifications are off, so your workout can\'t show on the lock screen or tell you when rest is up.',
    workoutNoticeFix: 'Turn on',
    workoutNoticeDismiss: 'Not now',
  ),
  onboarding: CopyOnboarding(
    next: 'Next',
    back: 'Back',
    profileFailed:
        'You still gotta pick your emoji mate. The menu has an option to change it.',
    marker: CopyOnboardingMarker(
      title: 'How do you identify',
      body: 'The hardest question in the whole signup.',
      refresh: 'These ones suck',
    ),
    unit: CopyOnboardingUnit(
      title: 'Favourite unit?',
      body: 'i.e. are you in America',
      pounds: 'Pounds',
      poundsBody:
          'Best for making you think you lift more because the number is larger.',
      kilograms: 'Kilograms',
      kilogramsBody: 'Best for science and everywhere except America',
    ),
    figure: CopyOnboardingFigure(
      title: 'Which looks most like you',
      body: 'They\'re shredded I know',
    ),
    weight: CopyOnboardingWeight(
      title: 'Bodyweight',
      body: 'Calories burned is calculated from body weight',
      field: 'Bodyweight',
      fromHealth: 'Get weight from {store}',
      note:
          'What\'s the point in working out if you aren\'t getting caloric credit for it.',
      failed: 'Setup failed. {error}',
    ),
    bot: CopyOnboardingBot(
      title: 'Let your bot help you get huge',
      body:
          'Everything in the app can be configured by any chat bot. Tell it what your goals are and it will use Schlift as the interface between you and getting huge.',
      addToClaude: 'Connect Claude',
      claudeFree: 'Works on the Claude Free Plan!!! (Nice)',
      connected: 'Nice, you connected {name}',
      askIntro: 'Start a chat with {name} and say something like:',
      askQuote:
          'yo, set me up a sweet workout routine in schlift, i want to be able to',
      askQuoteEquipment: 'and i have access to',
      askCopy: 'Copy this message',
      askGoals: [
        'hug my mum extra hard',
        'open kombucha bottles',
        'have guys comment on my arms',
        'bench 225 (sick)',
        'climb things like spiderman',
        'lift thors hammer',
      ],
      askEquipment: [
        'my cat',
        '20kg rice bag from apni mandi',
        'a door',
        'a full gym',
        'an empty gym',
        'my bodyweight',
      ],
      askExample:
          'The nonsense above is just an example, but you can use it if you want. Go back to your agent and chat with it about what you want. It will put a workout routine into Schlift for you. (Woah sweet!)',
      askAfter:
          'It can control everything for you, before or during a workout, including sharing workouts with your gym bros.',
      talked: 'Even nicer, you talked to {name}',
      built:
          'Here\'s what it built. If you don\'t like it, keep chatting, or accept below. You can start a chat any time and what it makes will come up here for you to accept again. It\'s sweet.',
      builtSomeone: 'your assistant',
      otherAi: 'Connect MCP myself',
      otherAiNote: 'for other agents',
      otherAiCopied:
          'MCP URL on your clipboard. Go to your agent and ask it how to add a custom MCP server.',
      waiting: 'Waiting for your bot to say hi',
      skip: 'Nah, I\'ll pick my own',
      done: 'Nicest, you picked a routine',
      doneAfter: 'Go get em tiger.',
      finish: 'Start lifting',
    ),
    templates: CopyOnboardingTemplates(
      title: 'Pick your favourites',
      body: 'You can add, remove, or edit them later. Pretty cool.',
      noneSelected: 'Pick at least one. Or one hundred.',
      finish: 'Start lifting',
    ),
  ),
  tapFeels: [
    CopyTapFeelsItem(id: 'none', name: 'None'),
    CopyTapFeelsItem(id: 'double_knock', name: 'Double knock'),
    CopyTapFeelsItem(id: 'confirm', name: 'Confirm'),
    CopyTapFeelsItem(id: 'reject', name: 'Reject'),
    CopyTapFeelsItem(id: 'virtual_key', name: 'Key'),
    CopyTapFeelsItem(id: 'keyboard_tap', name: 'Keyboard tap'),
    CopyTapFeelsItem(id: 'clock_tick', name: 'Clock tick'),
    CopyTapFeelsItem(id: 'context_click', name: 'Context click'),
    CopyTapFeelsItem(id: 'long_press', name: 'Long press'),
    CopyTapFeelsItem(id: 'text_handle_move', name: 'Text handle'),
    CopyTapFeelsItem(id: 'gesture_start', name: 'Gesture start'),
    CopyTapFeelsItem(id: 'gesture_end', name: 'Gesture end'),
    CopyTapFeelsItem(id: 'toggle_on', name: 'Toggle on'),
    CopyTapFeelsItem(id: 'toggle_off', name: 'Toggle off'),
    CopyTapFeelsItem(id: 'segment_tick', name: 'Segment tick'),
    CopyTapFeelsItem(id: 'segment_frequent_tick', name: 'Segment tick, soft'),
    CopyTapFeelsItem(id: 'drag_start', name: 'Drag start'),
    CopyTapFeelsItem(id: 'threshold_activate', name: 'Threshold on'),
    CopyTapFeelsItem(id: 'threshold_deactivate', name: 'Threshold off'),
    CopyTapFeelsItem(id: 'light', name: 'Light'),
    CopyTapFeelsItem(id: 'medium', name: 'Medium'),
    CopyTapFeelsItem(id: 'heavy', name: 'Heavy'),
    CopyTapFeelsItem(id: 'soft', name: 'Soft'),
    CopyTapFeelsItem(id: 'rigid', name: 'Rigid'),
    CopyTapFeelsItem(id: 'selection', name: 'Selection'),
    CopyTapFeelsItem(id: 'success', name: 'Success'),
    CopyTapFeelsItem(id: 'warning', name: 'Warning'),
    CopyTapFeelsItem(id: 'error', name: 'Error'),
  ],
  sounds: [
    CopySoundsItem(id: 'microwave_ding', name: 'Microwave ding'),
    CopySoundsItem(id: 'referee_whistle', name: 'Referee whistle'),
    CopySoundsItem(id: 'you_died', name: 'You died'),
    CopySoundsItem(id: 'notification', name: 'Notification'),
    CopySoundsItem(id: 'police_whistle', name: 'Police whistle'),
    CopySoundsItem(id: 'slide_whistle', name: 'Slide whistle'),
    CopySoundsItem(id: 'wolf_whistle', name: 'Wolf whistle'),
    CopySoundsItem(id: 'nature_whistle', name: 'Whistle'),
    CopySoundsItem(id: 'metallic_clang', name: 'Metallic clang'),
    CopySoundsItem(id: 'opening_bell', name: 'Opening bell'),
    CopySoundsItem(id: 'bell_ring', name: 'Bell ring'),
    CopySoundsItem(id: 'winner_bell', name: 'Winner bell'),
    CopySoundsItem(id: 'creepy_bell', name: 'Creepy bell'),
    CopySoundsItem(id: 'big_bell', name: 'Big bell'),
    CopySoundsItem(id: 'big_ben', name: 'Big Ben'),
    CopySoundsItem(id: 'dirty_siren', name: 'Dirty siren'),
    CopySoundsItem(id: 'mega_horn', name: 'Mega horn'),
    CopySoundsItem(id: 'kamata_grito', name: 'Kamata grito'),
    CopySoundsItem(id: 'angry_siren', name: 'Angry siren'),
    CopySoundsItem(id: 'car_horn', name: 'Vintage car horn'),
    CopySoundsItem(id: 'air_horn', name: 'Air horn'),
    CopySoundsItem(id: 'truck_horn', name: 'Truck horn'),
    CopySoundsItem(id: 'tada', name: 'Ta-da'),
  ],
  lostPasskey: CopyLostPasskey(
    button: 'Lost passkey?',
    title: 'Lost passkey',
    body:
        'This is so sad. Please double check if you saved the passkey in a random place. It could be in google chrome, the apple passwords app, your password manager - every app seems to include a password manager these days. If you looked really hard and still can\'t find it click below.',
    recoverButton: 'Make a new passkey',
  ),
  passkeyErrors: CopyPasskeyErrors(
    unknown:
        'That passkey isn\'t linked to an account any more. Delete it from your password manager and pick another, or tap Lost passkey.',
    notApproved:
        'this replacement passkey is not approved yet mate. please wait for it to be approved.',
    notVerified:
        'Your password manager didn\'t check it was you. Unlock it and try again.',
    alreadyHeld:
        'This password manager already has a passkey for this account. Save the new one somewhere else.',
    promptTimedOut:
        'Timed out waiting for your phone\'s passkey prompt. Try again.',
    wrongAccount: 'That passkey is for a different account.',
    cancelled: 'Passkey operation cancelled.',
    noneFound: 'No passkey found.',
    alreadyRegistered: 'This passkey is already registered.',
    notSupported: 'This device does not support passkeys.',
    googleSignIn: 'Sign in to Google first.',
    syncUnavailable: 'Passkey sync account unavailable.',
    last: 'That\'s your last passkey. Add another before you delete it.',
    failed: 'That passkey didn\'t work. Try again.',
  ),
  errors: CopyErrors(
    offline: 'Can\'t reach Schlift. Check your connection and try again.',
    broken: 'Something broke on our end. Try again in a minute.',
    phone: 'Your phone wouldn\'t do that. Try again.',
    refused: 'That didn\'t work. Try again.',
    gone: 'That\'s not there any more.',
    tooMany: 'Slow down. Try again in a few minutes.',
    signedOut: 'You\'ve been signed out. Sign in again.',
    ownInvite: 'That\'s your own code. Scan theirs.',
    notTrainedTogether:
        'You haven\'t trained with this person yet. Scan their code first.',
    notLetIn: 'You\'re not gym bros any more.',
    alreadyAsked: 'You\'ve already asked them. Give them a chance to answer.',
    askedRecently: 'You asked them not long ago. Give it a few minutes.',
    tooManyReports: 'That\'s 5 in an hour. Try again later.',
    tooManyQuotes: 'That\'s 3 in an hour. Have a lift and try again later.',
    notTraining: 'They\'ve stopped training. Save it for next time.',
    motivatedRecently: 'Easy. One every 5 minutes.',
    accountChanged: 'The account changed before that finished. Try again.',
    importOtherAccount:
        'That file is a different account. Sign out to open it.',
    importTooBig: 'That file is too big.',
    fileNotOurs: 'That\'s not a Schlift account file.',
    fileOld: 'That file is from an older app.',
    fileDamaged: 'That file is damaged.',
  ),
  logs: CopyLogs(
    title: 'Logs',
    copy: 'Copy',
    share: 'Share',
    clear: 'Clear',
    keep: 'Keep',
    search: 'Search',
    levels: CopyLogsLevels(
      all: 'All',
      info: 'Info',
      warn: 'Warn',
      error: 'Error',
    ),
    today: 'Today',
    yesterday: 'Yesterday',
    nothingToShare: 'No logs to share',
    copied: 'Copied {count} entries',
    clearTitle: 'Clear the log?',
    clearBody: 'Every entry on this phone goes, warnings and errors too.',
    empty: 'Nothing logged here',
  ),
  buildInfo: CopyBuildInfo(
    title: 'Build info',
    app: 'App',
    device: 'Device',
    watch: 'Watch',
    gitHash: 'Git hash',
    androidVersion: 'Android version',
    securityPatch: 'Security patch',
    iosVersion: 'iOS version',
    clockDelta: 'Clock delta',
    roundTrip: 'Round trip',
    watchInstalled: 'Watch installed',
    watchVersion: 'Watch version',
    watchUnheard: 'Not heard from yet',
    copy: 'Copy to clipboard',
    copied: 'Copied to clipboard',
  ),
  heartZones: CopyHeartZones(title: 'Time in zone'),
  recoveryAlert: CopyRecoveryAlert(
    body:
        'Someone made a new passkey for your account and asked Brendan to approve it. If that wasn\'t you, stop it.',
    deny: 'Not me',
  ),
  newPasskeyAlert: CopyNewPasskeyAlert(
    body: 'Mistakes were made, please add a new passkey',
    add: 'Add',
  ),
  workout: CopyWorkout(
    start: 'Start',
    done: 'Done',
    ready: 'Ready',
    lifting: 'Lifting',
    getReady: 'Get ready',
    paceGo: 'Go',
    paceLast: 'Last rep',
    howMany: 'How many?',
    howManyLess: 'One fewer',
    howManyMore: 'One more',
    circleSaid: CopyWorkoutCircleSaid(
      line: '{line}, {set}, {state}',
      pending: 'to do',
      next: 'up next',
      lifting: 'lifting now',
      done: 'done',
      zero: 'missed',
      skipped: 'skipped',
    ),
    yapping: 'Yapping',
    resting: 'Resting',
    allDone: 'Nice',
    choosing: 'Choosing workout',
    endWorkout: 'End workout',
    discardWorkout: 'Discard workout',
    discardTitle: 'Discard this workout?',
    discardBody:
        'It\'s gone from your history and your plans, as if it never happened. This can\'t be undone.',
    discardConfirm: 'Discard',
    discardCancel: 'Keep it',
    setLine: 'Set {n} of {m}',
    warmupLine: 'Warmup {n} of {m}',
    warmShort: 'Warm {count}',
    countShort: '{n} of {m}',
    maxReps: 'max reps',
    maxShort: 'max',
    warmupLabel: 'Warmup',
    workingLabel: 'Working',
    dropLabel: 'Drop',
    miniLabel: 'Mini',
    topLine: 'Top set',
    backoffLine: 'Back-off {n} of {m}',
    dropLine: 'Drop {n} of {m}',
    miniLine: 'Mini {n} of {m}',
    amrapLine: 'As many as you can',
    amrapLineMany: 'As many as you can, {n} of {m}',
    eachSide: 'each side',
    paceLine: '{seconds} s a rep',
    everyLine: 'every {time}',
    stylePulse: 'pulses',
    styleOneAndQuarter: 'one and a quarter reps',
    supersetLabel: 'Superset',
    circuitLabel: 'Circuit',
    upNext: 'Up\nnext',
    skipWarmups: 'Skip',
    firstTimeTitle: 'First time doing {exercise}.',
    firstTimeTest: 'Test me from {weight}',
    firstTimeStatus: 'First time!',
    watchFirstTimeStatus: 'Open phone!',
    nextTime: 'Next time: {plan}',
    afterMissLighter: 'Lighter after a miss: {weight}',
    afterMissRest: 'Extra rest after a miss',
    afterMissBoth: 'Extra rest after a miss, then {weight}',
    quickQuestion: 'How was that?',
    quickEasy: '🍰',
    quickPerfect: '👌',
    quickHard: '🥵',
    quickEasySpoken: 'Easy',
    quickPerfectSpoken: 'Perfect',
    quickHardSpoken: 'Hard',
    quickSkip: 'Skip',
    watchEachSide: 'each side',
    watchNext: 'Next',
    watchMinLeft: '{n} min',
    watchUnderAMin: '<1 min',
    watchMinOver: '+{n} min',
    watchRestUntil: 'till {time}',
    emptyBar: 'Bar',
    fixedBar: 'Fixed',
    hints: CopyWorkoutHints(
      ready: 'Tap the orange circle to start the set.',
      lifting: 'Tap the circle again when the set is done.',
      resting: 'Missed reps? Tap that circle once for each.',
      yapping: 'Rest is over. Tap the next circle to start.',
      allDone: 'That\'s everything. End the workout when you\'re ready.',
      answer: 'Tap how that went: easy, perfect or hard.',
    ),
  ),
  plan: CopyPlan(
    drops: '+{n} drops',
    calibration:
        'Calibration session due to new exercise. Go in and try your darndest.',
    estimate: '~{min} min',
    ramp: 'Ramp from {weight}',
    reasons: CopyPlanReasons(
      maxUp: 'Hit every rep. Max up to {max}.',
      maxFromMiss: 'Missed a rep. Max back to {max}.',
      held: 'Max held at {max}.',
      heldRushed: 'Held at {max}: you missed a set you didn\'t rest for.',
      heldStoppedEarly: 'Held at {max}: you stopped early.',
      timeOff: '{days} days off. Max cut to {max}.',
      firstTime: 'First time. A test set or two finds your weight.',
      firstTimeBodyweight: 'First time. Bottom of the range.',
      userSet: 'You set this on {date}.',
      rule: '{note}',
      deload: '{count} misses in a row. Weight down to {after}.',
      cycleStep: 'Step {n} of {of}: {pct}% of your max.',
      fallback:
          'Your programme\'s rule didn\'t work here, so it\'s planned the usual way.',
    ),
    versus: CopyPlanVersus(
      deltaRep: '{sign}{n} rep',
      deltaReps: '{sign}{n} reps',
      deltaSame: 'same',
      weightUp: 'Weight up to {after}',
      weightDown: 'Weight down to {after}',
      repsUpOne: 'Added one rep',
      repsUp: 'Added {n} reps',
      repsDownOne: 'Took off one rep',
      repsDown: 'Took off {n} reps',
      same: 'Same as last time',
      hit: 'You got every rep last time',
      missed: 'You missed reps last time',
      stoppedEarly: 'You stopped early last time',
      rushed: 'You missed a set you didn\'t rest for',
      sets: '{sets} sets today, {last} last time',
      timeOff: '{days} days off',
      saidEasy: 'You said it was easy last time',
      saidHard: 'You said it was hard last time',
    ),
    override: CopyPlanOverride(
      body: 'Your weight and reps. I carry on from here.',
      weight: 'Weight',
      reps: 'Reps',
      sets: 'Sets',
      setsAuto: 'The programme\'s number',
      save: 'Save',
      remove: 'Let the plan decide',
      custom: 'yours',
    ),
  ),
  exercise: CopyExercise(
    peakMax: 'Peak max',
    heaviestSet: 'Heaviest set',
    mostReps: 'Most reps',
    biggestSession: 'Biggest session',
    longestBreak: 'Longest break',
    breakDays: '{days} days',
    pace: 'Pace',
    perWeek: '{n} a week',
    lastTrained: 'Last trained',
    today: 'Today',
    yesterday: 'Yesterday',
    daysAgo: '{days} days ago',
    gain: 'Gain',
    gainSince: 'since {date}',
    noneInSpan: 'None in the last {span}.',
    noneHere: 'Nothing in this stretch.',
    empty: 'No completed sets for this lift yet.',
    estimatedMax: 'estimated 1 rep max',
    heaviestLastTime: 'latest',
    legendMax: '1RM trend',
    legendHeaviest: 'Heaviest set',
    legendReps: 'Most reps',
    reps: '{n} reps',
    sessions: 'Sessions',
    totalSets: 'Total sets',
    volume: 'Volume',
    sessionLine: '{sets} sets · {volume}',
  ),
  yourData: CopyYourData(
    title: 'Import/Export',
    exportButton: 'Export',
    exportAbout:
        'This is everything we know about you. It\'s in SQLite, so ask Claude how to read it.',
    exportGo: 'Sweet',
    exporting: 'Packing it up…',
    exported: 'Ready: {size}',
    saved: 'Saved: {size}',
    importButton: 'Import',
    importing: 'Bringing it back…',
    imported: 'Done. Anything this phone was missing from the file is added.',
    otherTitle: 'Add {name}\'s training?',
    otherTitleNoName: 'Add another account\'s training?',
    otherBody:
        'Their workouts, lifts, body weight and measurements get added to yours, and count towards what you lift next. Your programme and settings stay as they are.',
    otherAdd: 'Add it',
    otherCancel: 'No thanks',
    exportFailed: 'Export failed: {error}',
    importFailed: 'Import failed: {error}',
    otherShareBefore: 'Or choose',
    otherShareApp: 'Schlift',
    otherShareAfter: 'when exporting',
    supported: 'Supported apps',
    supportedApps: ['Strong', 'Hevy', 'StrongLifts', 'Schlift - obviously'],
    sortRow: 'Sort imported lifts',
    sortRowSub: '{n} waiting',
  ),
  sortLifts: CopySortLifts(
    title: 'Sort lifts',
    intro:
        '{n} exercises from your import aren\'t one of your lifts yet. Say what each one is: one of yours after all, or a lift of its own.',
    aiHint: 'Or ask your AI to sort them for you (Connect AI, in the menu).',
    none:
        'Nothing to sort. Every exercise you brought in is one of your lifts.',
    guessed: 'Counts for {muscles}',
    maybeHeading: 'Maybe',
    isMine: 'One of my other lifts…',
    keep: 'A lift of its own',
    keepSub: 'Check what it trains next',
    confirmTitle: 'Count it as {lift}?',
    confirmBody:
        'Every workout with {name} counts for {lift} from now on: its sets, progress and history. {name} leaves your lifts.',
    confirm: 'Count it',
    cancel: 'Cancel',
    moved: '{n} workouts now count for {lift}.',
    failed: 'Couldn\'t sort it: {error}',
  ),
  saveWorkout: CopySaveWorkout(
    title: 'Save workout',
    ratingTitle: 'How was it?',
    latestWeight: 'Latest weight',
    latestWeightAdd: 'Add yours, for your calories',
    rating1Face: '👨‍🍳',
    rating1: 'Cooked',
    rating2Face: '🧀',
    rating2: 'Mid',
    rating3Face: '🗿',
    rating3: 'Solid',
    rating4Face: '🫈',
    rating4: 'Strong',
    rating5Face: '🆒',
    rating5: 'Cool',
    noteTitle: 'Notes',
    noteHint: 'I want to hear what you have to say',
    save: 'Save',
    discard: 'Discard',
  ),
  matchProgram: CopyMatchProgram(
    title: 'Update {workout} to match?',
    body: 'You changed it today. This is how it would be from now on.',
    no: 'Just today',
    yes: 'Update it',
  ),
  exercisePicker: CopyExercisePicker(
    searchHint: 'Search exercises…',
    all: 'All',
    empty: 'No exercises found',
    title: 'Add exercises',
    addOne: 'Add 1 exercise',
    addMany: 'Add {n} exercises',
    discardTitle: 'Leave without adding them?',
    discardBody: 'The exercises you picked won\'t be added.',
    discardConfirm: 'Leave',
    discardCancel: 'Keep picking',
    yours: 'Yours',
    everything: 'Everything',
    showAll: 'Show all',
    moreWays: '{n} more ways',
    moreWaysOne: '1 more way',
    sameIdea: 'Same idea',
    inWorkout: 'Already in this workout',
    nothingCalled: 'Nothing called that.',
    nothingFiltered: 'Nothing here with those filters.',
    nearest: 'Nothing with all of that. These are the nearest.',
    clear: 'Clear',
    make: 'Make “{name}” your own',
  ),
  heartRate: CopyHeartRate(
    title: 'Heart rate',
    bpm: 'BPM',
    resting: 'zzz {bpm}',
    latest: 'Latest',
  ),
  joinRequest: CopyJoinRequest(
    wants: '{name} wants to train with you',
    someone: 'A friend',
    decline: 'Decline',
    accept: 'Accept',
    expired: 'Request expired, they may not like you any more.',
  ),
  push: CopyPush(expired: 'That\'s over now.', ok: 'OK'),
  multiplayer: CopyMultiplayer(
    updateFirst: 'No multiplayer for you until you update. Just update mate.',
    title: 'Multiplayer',
    scan: 'Scan',
    scanPrompt: 'Point at your friend’s code',
    scanCancel: 'Cancel',
    shareLink: 'Share link',
    shareText: 'Join my workout on Schlift: {url}',
    twoGroups:
        'Two groups can\'t be joined together. Leave your group if you want to join.',
    leave: 'Leave werkout',
    leaveTitle: 'Leave the werkout?',
    leaveBody:
        'You keep your workout and carry on solo. The others carry on without you.',
    leaveConfirm: 'Leave',
    leaveCancel: 'Stay',
    friends: 'Gym bros',
    friendsEmpty:
        'No gym bros yet. Do a session with someone (scan their code or open their link) and they’ll show up here to re-invite in one tap.',
    togetherTitle: 'Got friend?',
    ask: 'Ask',
    pending: 'Pending',
    recently: 'recently',
    today: 'today',
    yesterday: 'yesterday',
    daysAgo: '{n} days ago',
    weeksAgo: '{n}w ago',
    monthsAgo: '{n}mo ago',
    yourCode: 'Your code',
    removeFriend: 'Not bros anymore',
    removeTitle: 'Saying goodbye?',
    removeBody: 'Parting ways is such sweet sorrow',
    removeConfirm: 'Remove',
    removeCancel: 'Keep',
    suggestWorkout: 'Suggest a workout',
    leaderboard: 'Leaderboard',
  ),
  gymBro: CopyGymBro(
    liftingSince: 'Lifting since {month}',
    notifyOn: 'Telling you when they start. Tap to stop.',
    notifyOff: 'Tell me when they start training',
    training: 'Training literally right now!!!!!',
    totalTime: 'Total',
    motivate: 'Motivate!',
    huger: 'huger\nsince {month}',
    hugerSinceStart: 'huger\nsince starting',
    streakBig: 'weeks straight,\nnothing skipped',
    workoutDone: 'workout',
    workoutsDone: 'workouts',
    setDone: 'set',
    setsDone: 'sets',
    dayThisMonth: 'day this month',
    daysThisMonth: 'days this month',
    gymStreak: 'wk gym streak',
    muscleStreak: 'wk muscle streak',
    weeks: '{n} wk',
    none: '–',
    achievement: '1 achievement',
    achievements: '{n} achievements',
    lift: 'Lift',
    ago: '6M ago',
    atStart: 'Start',
    max: '1RM',
    change: 'Change',
    unitReps: 'reps',
    unitSeconds: 'sec',
    unitMetres: 'm',
    liftsNone: 'Their lifts show up here after a couple of weeks of each.',
    liftsNoneOwn: 'Your lifts show up here after a couple of weeks of each.',
    youAnd: 'You and {name} together',
    you: 'You',
    setsIn: 'sets in {n} workouts',
    setsInOne: 'sets in 1 workout',
    togetherNone: 'Train together and what you do to each other shows up here.',
    moreYap: 'more yap together',
    lessYap: 'less yap together',
    restKeyBefore: 'An average rest, ',
    restKeyPlanned: 'planned',
    restKeyBetween: ' then ',
    restKeyYapping: 'yapping',
    youAlone: 'You alone',
    youWith: 'You with {name}',
    nameAlone: '{name} alone',
    nameWith: '{name} with you',
    pureChat: ' of pure chat so far.',
    better: 'Better together?',
    alone: 'Alone',
    together: 'Together',
    repsDone: 'Planned reps done',
    setsAWorkout: 'Sets a workout',
    recordsInTen: 'Records per 10 workouts',
    compareNone:
        'Three workouts together and three apart, and you\'ll see what you do to each other.',
    failed: 'Couldn\'t get their numbers.',
    failedOwn: 'Couldn\'t get your numbers.',
    editProfile: 'Change your emoji and colour',
  ),
  achievements: CopyAchievements(
    count: '{n} of {all} achievements',
    comingSoon: 'Achievements coming soon',
    nearly: 'Nearly there',
    notYet: 'Not yet',
    secretName: 'Secret',
    secretBody: 'Don\'t worry about it',
    won: 'Achievement unlocked',
    unlockAll: 'Unlock them all (debug only)',
    n00b: CopyAchievementsN00b(
      name: 'n00b',
      body: 'Complete your first workout',
      said: 'We\'ve all got to start somewhere.',
    ),
    gainz: CopyAchievementsGainz(
      name: 'Gainz',
      body: 'Get a lift up 10%',
      said: 'The only person you need to be better than is yourself yesterday.',
    ),
    diverseGainz: CopyAchievementsDiverseGainz(
      name: 'Diverse gainz',
      body: 'Get 5 lifts up 10% each',
      said: 'You gain indiscriminately, this is nice.',
    ),
    bucketGainz: CopyAchievementsBucketGainz(
      name: 'Bucket-o-gainz',
      body: 'Get 10 lifts up 10% each',
      said: 'Imagine a bucket full of gainz.',
    ),
    streaker: CopyAchievementsStreaker(
      name: 'Streaker',
      body: 'Work out every week for 4 weeks in a row',
      said: 'Not the naked kind',
    ),
    kilostreaker: CopyAchievementsKilostreaker(
      name: 'Kilostreaker',
      body: 'Work out every week for 8 weeks in a row',
      said: 'Somebody catch them',
    ),
    megastreaker: CopyAchievementsMegastreaker(
      name: 'Megastreaker',
      body: 'Work out every week for 26 weeks in a row',
      said: 'You are very committed. I\'m proud of you.',
    ),
    gigastreaker: CopyAchievementsGigastreaker(
      name: 'Gigastreaker',
      body: 'Work out every week for 52 weeks in a row',
      said:
          'Unbelievable, a whole year without missing a week. You can put this one on your resume.',
    ),
    moon: CopyAchievementsMoon(
      name: 'When you is de moon',
      body:
          'Lift the weight of a fish finger the size of a garage in one workout',
      said: 'Imagine that, a fish finger as big as a garage!',
    ),
    deciwerkout: CopyAchievementsDeciwerkout(
      name: 'Deciwerkout',
      body: 'Do 10 workouts',
      said:
          'You could count the number of workouts you\'ve done using your fingers, but then you\'d run out.',
    ),
    toeWorkout: CopyAchievementsToeWorkout(
      name: 'Toe Workout',
      body: 'Do 20 workouts',
      said:
          'You had to get out your toes as well to count the number of workouts you\'ve done',
    ),
    bodyTemperature: CopyAchievementsBodyTemperature(
      name: 'Body temperature in Farenheit',
      body: 'Do 100 workouts',
      said: 'The only thing i can think of that is 100',
    ),
    nice: CopyAchievementsNice(
      name: 'Nice',
      body: 'Do 69 workouts',
      said: 'Nice',
    ),
    lifer: CopyAchievementsLifer(
      name: 'Lifer',
      body: 'Do 1000 workouts',
      said: 'You should definitely be huge at this point. Good job.',
    ),
    readyPlayer2: CopyAchievementsReadyPlayer2(
      name: 'ready player 2',
      body: 'Work out with another person',
      said:
          'If working out by yourself is fun, werking out with someone else is two funs',
    ),
    squadGoals: CopyAchievementsSquadGoals(
      name: 'squad goals',
      body: 'Work out with 4 other people at once',
      said: 'Yapping guaranteed',
    ),
    influencer: CopyAchievementsInfluencer(
      name: 'Viral Marketing',
      body: 'Work out with 10 other people at once',
      said: 'Not sure if the UI can handle this tbh. Lmk how it went.',
    ),
    datAss: CopyAchievementsDatAss(
      name: 'dat ass',
      body: 'Do a workout where every exercise is for glutes',
      said:
          'be warned this kind of behaviour leads to needing to buy new pants.',
    ),
    curlsForDaBoys: CopyAchievementsCurlsForDaBoys(
      name: 'curls for da boys',
      body: 'Do a workout where every exercise is for arms',
      said: 'Illegal behaviour for those in a relationship',
    ),
    first: CopyAchievementsFirst(
      name: 'first',
      body:
          'Be the first person to finish a workout on a new version of the app',
      said:
          'Brendan releases very frequently you can probably get this pretty easily.',
    ),
    bench1You: CopyAchievementsBench1You(
      name: 'bench 1 you',
      body: 'Bench your bodyweight',
      said:
          'For some reason this is harder than doing a pushup, i\'m sure it\'s something to do with angles.',
    ),
    squat2You: CopyAchievementsSquat2You(
      name: 'Squat 2 you',
      body: 'Squat twice your bodyweight',
      said: 'this is useful if you ever need to standup twice at the same time',
    ),
    squat1You: CopyAchievementsSquat1You(
      name: 'squat 1 you',
      body: 'Squat your bodyweight',
      said:
          'useful for getting up out of chairs while you\'re sitting on yourself',
    ),
    deadlift3You: CopyAchievementsDeadlift3You(
      name: 'deadlift 3 you',
      body: 'Deadlift 3 times your bodyweight',
      said: 'You\'re either really strong or really light, or possibly both',
    ),
    goodAchievement: CopyAchievementsGoodAchievement(
      name: 'This is a good achievement',
      body: 'Bench press the bar',
      said: 'I\'m proud of you. Keep going.',
    ),
    quiche: CopyAchievementsQuiche(
      name: 'Quiche',
      body: 'Finish a workout with at least 5 sets in under 15 minutes',
      said: 'it\'s pronouncecd Quickie',
    ),
    goldStandard: CopyAchievementsGoldStandard(
      name: 'The Gold Standard',
      body: 'Bench 2 plates',
      said: 'People won\'t ask but you will tell them you can do this.',
    ),
    magicPudding: CopyAchievementsMagicPudding(
      name: 'The Magic Pudding',
      body: 'Do two workouts in one day',
      said: 'Cut-an-come-again workout',
    ),
    prodigalBro: CopyAchievementsProdigalBro(
      name: 'The Prodigal Bro',
      body: 'Come back after 30 days off',
      said: 'I missed you, welcome back.',
    ),
    moreIsMore: CopyAchievementsMoreIsMore(
      name: 'More is More',
      body: 'Do 10 different exercises in 1 workout',
      said: 'Abundance mindset in the gym is key to being huge',
    ),
    benchmaxxing: CopyAchievementsBenchmaxxing(
      name: 'Benchmaxxing',
      body:
          'Do a single rep in a set on the bench at or above your current max',
      said: 'I believe you can do it, don\'t hurt yourself',
    ),
    motivationalTweaker: CopyAchievementsMotivationalTweaker(
      name: 'Motivational Tweaker',
      body: 'Send a motivation',
      said: 'Friends, countrymen, lend me your earwax',
    ),
    noLlmsAllowed: CopyAchievementsNoLlmsAllowed(
      name: 'No LLMs Allowed',
      body: 'Submit a motivational quote and have it accepted',
      said: 'Give a motivation get a motivation.',
    ),
    clout: CopyAchievementsClout(
      name: 'Influencer',
      body: 'Download a share artifact',
      said: 'Let me borrow your clout to spread the good word.',
    ),
    manyReleases: CopyAchievementsManyReleases(
      name: 'Yes there are a lot of releases',
      body: 'Use 10 releases of the app',
      said: 'Do not complain about downloading updates every other day please.',
    ),
    vibePeruser: CopyAchievementsVibePeruser(
      name: 'Change watcher',
      body: 'Open the release notes',
      said: 'That\'s a lot of changes....',
    ),
    picky: CopyAchievementsPicky(
      name: 'Picky',
      body: 'Change your emoji 3 times',
      said: 'You had to get the vibe just right',
    ),
    newYear: CopyAchievementsNewYear(
      name: 'New year new busy gym',
      body: 'Workout on Jan 1',
      said:
          'New year\'s resolutions are great until you have to find a squat rack in a gym.',
    ),
    gymmas: CopyAchievementsGymmas(
      name: 'Merry Gymmas',
      body: 'Workout on December 25th',
      said: 'Curling presents doesn\'t count as a workout.',
    ),
    yapfessional: CopyAchievementsYapfessional(
      name: 'Léon: the yapfessional',
      body:
          'Yap for over 1 hour in a workout. No cheating just leaving it on at the end',
      said: 'You just have a lot to catch up on',
    ),
    hugeBird: CopyAchievementsHugeBird(
      name: 'Early huge bird gets the worm',
      body: 'Workout between 3am and 6am',
      said: 'This is not the natural order of things',
    ),
    hugeOwl: CopyAchievementsHugeOwl(
      name: 'Night huge owl',
      body: 'Workout between 10pm and 3am',
      said:
          'I\'ve never seen an owl in the gym but i bet if i did see one it would be you.',
    ),
    daClub: CopyAchievementsDaClub(
      name: 'In Da club',
      body: 'Do a set of squat, bench and deadlift that add up to 1000lb',
      said: 'I don\'t judge how you split this up.',
    ),
    infiniteGrowth: CopyAchievementsInfiniteGrowth(
      name: 'fairy tales of eternal hugeness growth',
      body: 'Double any lift from where you start',
      said: 'This sounds nice, and you made it possible!',
    ),
    bestGymBros: CopyAchievementsBestGymBros(
      name: 'Best gym bros',
      body: 'Do 25 workouts with the same gym bro',
      said: 'You must like each other',
    ),
    tourDeFrance: CopyAchievementsTourDeFrance(
      name: 'Tour de France',
      body: 'Work out with 10 different people',
      said: 'Something to do with bicycles',
    ),
    grimSpotter: CopyAchievementsGrimSpotter(
      name: 'Don\'t spot me I\'m here to die',
      body: 'Miss a rep in a benchpress',
      said: 'The only way to spot someone.',
    ),
    workouts10: CopyAchievementsWorkouts10(
      name: 'Double digits',
      body: '10 workouts',
    ),
    workouts50: CopyAchievementsWorkouts50(
      name: 'Half ton',
      body: '50 workouts',
    ),
    workouts100: CopyAchievementsWorkouts100(
      name: 'Centurion',
      body: '100 workouts',
    ),
    workouts250: CopyAchievementsWorkouts250(
      name: 'Part of the furniture',
      body: '250 workouts',
    ),
    streak4: CopyAchievementsStreak4(
      name: 'On a roll',
      body: 'Every planned workout, 4 weeks straight',
    ),
    streak13: CopyAchievementsStreak13(
      name: 'Quarter of a year',
      body: 'Every planned workout, 13 weeks straight',
    ),
    streak26: CopyAchievementsStreak26(
      name: 'Half a year',
      body: 'Every planned workout, 26 weeks straight',
    ),
    streak52: CopyAchievementsStreak52(
      name: 'Married to it',
      body: 'Every planned workout for a whole year',
    ),
    muscles4: CopyAchievementsMuscles4(
      name: 'Nothing left out',
      body: 'Every muscle trained, 4 weeks straight',
    ),
    legs8: CopyAchievementsLegs8(
      name: 'Leg day truther',
      body: '8 weeks, no legs skipped',
    ),
    sets1000: CopyAchievementsSets1000(name: 'A grand', body: '1,000 sets'),
    sets5000: CopyAchievementsSets5000(name: 'Five large', body: '5,000 sets'),
    lift25: CopyAchievementsLift25(
      name: 'Quarter pounder',
      body: 'One lift up 25%',
    ),
    lift50: CopyAchievementsLift50(
      name: 'Half as huge again',
      body: 'One lift up 50%',
    ),
    lift100: CopyAchievementsLift100(
      name: 'Twice the human',
      body: 'One lift doubled',
    ),
    records3: CopyAchievementsRecords3(
      name: 'Hat trick',
      body: 'Three new bests in one workout',
    ),
    dawn: CopyAchievementsDawn(name: 'Dawn patrol', body: 'Lifting before 6am'),
    night: CopyAchievementsNight(
      name: 'Night shift',
      body: 'Lifting after 10pm',
    ),
    yapper: CopyAchievementsYapper(
      name: 'Certified yapper',
      body: 'Double the rest, all workout',
    ),
    bro25: CopyAchievementsBro25(
      name: 'Joined at the hip',
      body: '25 workouts with the same gym bro',
    ),
    rack4: CopyAchievementsRack4(
      name: 'Full rack',
      body: 'Four of you training at once',
    ),
    comeback: CopyAchievementsComeback(
      name: 'The comeback',
      body: 'Back after three weeks off',
    ),
    christmas: CopyAchievementsChristmas(
      name: 'No days off',
      body: 'Trained on Christmas Day',
    ),
    twoADay: CopyAchievementsTwoADay(
      name: 'Seconds, please',
      body: 'Two workouts in one day',
    ),
    movedIn: CopyAchievementsMovedIn(
      name: 'Moved in',
      body: 'Three hours in one workout',
    ),
    workouts69: CopyAchievementsWorkouts69(name: 'Nice', body: '69 workouts'),
  ),
  motivate: CopyMotivate(
    title: 'Motivate them, but not too hard',
    hints: [
      'e.g. i respect you more because you\'re lifting right now.',
      'e.g. that weight might seem heavy but it\'s actually light weight baby',
      'e.g. i\'m so proud of you',
      'e.g. good job on all the lifting mate',
      'e.g. if you were a dinosaur you\'d be the diplodocus (confusion motivation)',
    ],
    send: 'Send',
    sent: 'Your gym bro has just been motivated, this is nice.',
    cancel: 'Cancel',
    from: 'From {name}',
    thanks: 'Ok, thanks?',
  ),
  leaderboard: CopyLeaderboard(
    title: 'Leaderboard',
    motto: 'The only person you need to be better than is you yesterday.',
    mottoAlso: 'And also someone else compared to their yesterday.',
    gymStreak: 'Gym streak',
    muscleStreak: 'Muscle streak',
    yap: 'Yap',
    huger: 'Huger',
    gymStreakAbout: 'Weeks in a row with every planned workout done.',
    muscleStreakAbout: 'Weeks in a row with every muscle\'s sets in.',
    yapAbout: 'How far over the prescribed rest they go. Lowest wins.',
    hugerAbout: 'How much stronger than 6 months ago, on average.',
    warmingUp: 'Warming up: {name}',
    you: 'You',
    nobody: 'Nobody has a number for this yet.',
    failed: 'Couldn\'t get the leaderboard.',
  ),
  menu: CopyMenu(
    lifts: 'Lifts',
    body: 'Measure',
    history: 'History',
    logout: 'Logout',
    logoutTitle: 'Log out?',
    logoutBody: 'This is permanent until you log back in again',
    logoutCancel: 'Cancel',
    settings: 'Settings',
    workouts: 'Workouts',
    time: 'Time',
    version: 'v{version}',
    programme: 'Programme',
    muscles: 'Muscles',
    connectAi: 'Connect AI',
    importExport: 'Import/Export',
    reportBug: 'Bug/feature',
    motivation: 'Suggest Motivations',
    multiplayer: 'Multiplayer',
  ),
  foods: CopyFoods(
    title: 'Count your calories in',
    each: '{kcal} kcal each',
    save: 'Save',
    burger: 'Burger',
    burgerEmoji: '🍔',
    avocado: 'Avocado',
    avocadoEmoji: '🥑',
    meatPie: 'Meat pie',
    meatPieEmoji: '🥧',
    rice: 'Rice',
    riceEmoji: '🍚',
    wholeChicken: 'Chicken',
    wholeChickenEmoji: '🐔',
    wholeHamster: 'Hamster',
    wholeHamsterEmoji: '🐹',
    regularPotato: 'Regular potato',
    regularPotatoEmoji: '🥔',
    specialPotato: 'Special potato',
    specialPotatoEmoji: '🥔',
    gummy: 'Gummy',
    gummyEmoji: '🍬',
    beer: 'Beer',
    beerEmoji: '🍺',
    dietCoke: 'Diet Coke',
    dietCokeEmoji: '🥤',
    magic: 'Soy magic',
    magicEmoji: '☕',
    oatLatte: 'Oat milk latte',
    oatLatteEmoji: '🥛',
    pickle: 'Pickle',
    pickleEmoji: '🥒',
    octopus: 'Octopus',
    octopusEmoji: '🐙',
    gasGallon: 'Gallon of gas',
    gasGallonEmoji: '⛽',
    egg: 'Egg',
    eggEmoji: '🥚',
    timTam: 'Tim Tam',
    timTamEmoji: '🍫',
    mintSlice: 'Mint Slice',
    mintSliceEmoji: '🟤',
  ),
  reportBug: CopyReportBug(
    title: 'Bug/feature',
    whatLabel: 'What\'s broken, or what you want',
    whatHint: 'eg. I have a skill issue',
    moreLabel: 'More about it',
    moreHint: 'eg. What you were doing, or what it should do',
    newTicket: 'New',
    none: 'Nothing yet. Found a bug, or want something? Tap New.',
    loadFailed: 'Couldn\'t load your tickets. Pull down to try again.',
    ticket: 'Ticket #{id}',
    about: '#{id} · {date} · {state}',
    open: 'Waiting to be judged',
    answered: 'Answered',
    closed: 'Closed',
    reply: 'Reply · {date}',
    photoNotLoaded: 'Couldn\'t load the photo.',
    noReply: 'No reply yet.',
    thanks:
        'Thankyou for contributing to Schlift. If what you\'ve said is a good idea or an actual bug I will get to it. If it\'s neither I will judge you.',
    done: 'Done',
    addPhoto: 'Add a photo',
    removePhoto: 'Remove the photo',
    photoFailed: 'Couldn\'t read that photo. Try another.',
    logsNote:
        'The app\'s log of the last five minutes goes with it, and your watch\'s of the last hour, in case it\'s a bug.',
    send: 'Send',
    failed: 'Couldn\'t send it: {error}',
  ),
  setLog: CopySetLog(
    emptyTitle: 'No sets yet',
    emptyBody: 'Get schlifting mate',
    deleteTitle: 'Delete Completed Set?',
    deleteBody: 'Remove set {weight} × {reps}? This cannot be undone.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
  ),
  workoutNotes: CopyWorkoutNotes(
    button: 'Note',
    aboutWorkout: 'Workout',
    hint: 'How\'s it going?',
    title: 'Note',
    draftTitle: 'Draft',
    editTitle: 'Editing note',
    submit: 'Submit',
    delete: 'Delete',
    cancel: 'Cancel',
    draftTag: 'Draft',
    deleteTitle: 'Delete this note?',
    workoutNote: 'Workout note',
    allNotes: 'All notes on this lift',
  ),
  clockPage: CopyClockPage(
    title: 'Time',
    workout: 'Workout',
    addTimer: 'Add timer',
    addStopwatch: 'Add stopwatch',
    timer: 'Timer',
    stopwatch: 'Stopwatch',
    edit: 'Change time',
    done: 'Done',
    start: 'Start',
    pause: 'Pause',
    reset: 'Reset',
    remove: 'Remove',
    fullscreen: 'Fullscreen',
    exitFullscreen: 'Leave fullscreen',
    planned: 'Planned {time}',
    projected: 'Now {time}',
    left: '{time} left',
  ),
  plates: CopyPlates(
    eachSide: 'each side',
    fixedBar: 'Fixed bar',
    custom: '{weight} (custom)',
  ),
  adjustWeight: CopyAdjustWeight(
    warmupNow: 'This warmup',
    working: 'Working sets',
    sets: 'Sets',
    done: 'Done',
    remove: 'Remove',
    removeTitle: 'Remove {exercise}?',
    removeBody: 'Sets you already did stay.',
    removeConfirm: 'Remove',
    removeCancel: 'Cancel',
    rest: 'Rest',
    amrap: 'As many as you can',
    amrapNone: 'Off',
    amrapLast: 'Last set',
    amrapEvery: 'Every set',
    oneSet: 'Change one set',
    swap: 'Swap for…',
    swapTitle: 'Swap {exercise} for',
    easier: 'Easier',
    harder: 'Harder',
    superset: 'Superset with…',
    supersetLeave: 'Take out of superset',
    supersetPickTitle: 'Superset {exercise} with',
    supersetPickConfirm: 'Superset',
    addTitle: 'Add {exercise}',
    addConfirm: 'Add',
    addFinding:
        'You haven\'t done this one yet, so it starts by finding your weight.',
  ),
  setForm: CopySetForm(
    reps: 'Reps',
    seconds: 'Seconds',
    metres: 'Metres',
    every: 'Start every',
    pace: 'Rep every',
    paceOff: 'Off',
    paceValue: '{seconds} s',
    paceNote: 'Ticks each rep. Needs this screen on, or a watch.',
    toSeconds: 'Count seconds instead',
    toReps: 'Count reps instead',
    toEvery: 'Start a set every so often instead',
    toRest: 'Rest between sets instead',
    typedSeconds: ' s',
    less: '{what}, less',
    more: '{what}, more',
  ),
  liveEdit: CopyLiveEdit(
    save: 'Save',
    refusedPace:
        'Those reps don\'t fit in the time before the next set starts.',
    refused: 'That can\'t be changed that way now.',
    undo: 'Undo: {what}',
    sets: '{exercise} {what}',
    whatWeight: 'weight',
    whatReps: 'reps',
    whatSets: 'sets',
    whatRest: 'rest',
    whatEvery: 'timing',
    whatPace: 'pace',
    whatAmrap: 'max reps',
    whatAnd: '{some} and {last}',
    changed: '{exercise} changed',
    added: '{exercise} added',
    removed: '{exercise} removed',
    swapped: '{to} for {from}',
    order: 'new order',
    superset: '{exercise} superset',
    noSuperset: '{exercise} out of its superset',
    warmupsSkipped: '{exercise} warmup skipped',
    accepted: 'what you accepted',
  ),
  setEdit: CopySetEdit(
    warmup: 'Warmup {n}',
    working: 'Set {n}',
    done: 'Done',
    restAfter: 'Rest after',
    amrap: 'As many as you can',
    skip: 'Skip',
    unskip: 'Don\'t skip',
    remove: 'Remove set',
    undo: 'Undo set',
    close: 'Done',
    hint: 'Change this set',
  ),
  restNow: CopyRestNow(title: 'Rest', end: 'End rest', done: 'Done'),
  weightPicker: CopyWeightPicker(
    eachDumbbell: 'each dumbbell',
    dumbbellTotal: '{total} total',
    oneDumbbell: 'one dumbbell',
  ),
  templateUpdate: CopyTemplateUpdate(
    newConfirm: 'Save template',
    nameLabel: 'Template name',
    saveFailed: 'Could not save: {error}',
  ),
  participant: CopyParticipant(noWorkout: 'No workout yet.'),
  follow: CopyFollow(
    chip: '{username}: {workout}',
    skipped: 'Not in your programme, so left out: {lifts}',
    intro:
        'You\'ll be following {username}. Any changes they make during the workout will automatically appear on your phone. You also have to be nice to them and give them compliments.',
    following: 'Following {username}',
    breakUpBody:
        'You are following {username}. Do you want to break up? If not but you want that change, ask them to make the change and it will update for you too. What a great feature.',
    breakUp: 'Break up',
    keepFollowing: 'Keep following',
  ),
  health: CopyHealth(
    storeAndroid: 'Health Connect',
    storeIos: 'Apple Health',
    uploaded: 'Successfully uploaded to {store}',
    uploadFailed: 'Failed to sync workout to {store}',
  ),
  changelog: CopyChangelog(
    title: 'Changelog',
    sub: 'Everything that changed, release by release',
    searchHint: 'Search changes',
    noneFound: 'Nothing like that has changed. Yet.',
  ),
  notifications: CopyNotifications(
    title: 'Notifications',
    groupWorkout: 'Your workouts',
    groupPeople: 'Gym bros',
    groupSchlift: 'Schlift',
    status: 'Workout status',
    statusSub: 'Your set and rest on the lock screen',
    rest: 'Rest timer',
    restSub: 'When your rest is up',
    timer: 'Timers',
    timerSub: 'When a timer you added runs out',
    due: 'Workout reminders',
    dueSub: 'When your next workout is due, never before 7am or after 9pm',
    friends: 'Friends training',
    friendsSub: 'When a friend you follow starts a workout',
    requests: 'Requests to train',
    requestsSub: 'When someone wants to train with you',
    changes: 'Programme changes',
    changesSub: 'When a friend or your AI sends you changes, or uses yours',
    replies: 'Tickets and quotes',
    repliesSub: 'When something you sent me has been judged',
    year: 'Your year',
    yearSub: 'On January 1, when your year is done and counted',
  ),
  timerNotification: CopyTimerNotification(
    title: 'Timer went off mate',
    body: 'Time\'s up.',
  ),
  restNotification: CopyRestNotification(
    title: 'Rest Complete',
    nextUp: 'Next up: {exercise}, {set}',
    nextUpWarmup: 'Next up: Warmup {exercise}, {set}',
    allDone: 'All sets complete!',
    setTitle: 'Set done',
    setBody: '{exercise}: {reps}. Tap when you\'re finished.',
  ),
  invite: CopyInvite(invalid: 'Invalid invite code'),
  sessionExpired:
      'Your login expired mate. Plz sign in again to continue syncing to someone else\'s computer (the cloud).',
  updateRequired: CopyUpdateRequired(
    title: 'Update needed',
    body:
        'New app version lovingly crafted for you is ready. Download it to continue.',
    button: 'Update',
    pageBody:
        'I have been working hard and have released a fantastic new version of Schlift for you. Please update your app to experience the joys it has to offer.',
    present: '🎁',
  ),
  errorDialog: CopyErrorDialog(title: 'Error', ok: 'OK'),
  templateEditor: CopyTemplateEditor(
    newTitle: 'New workout',
    editTitle: 'Edit workout',
    nameHint: 'Name, e.g. Push, Legs, Tuesday',
    empty:
        'Nothing in here yet. Add some exercises, then tap one to change how it\'s done.',
    removeLift: 'Take this lift out',
    addExercises: 'Add exercises',
    save: 'Save',
    saveFailed: 'Could not save: {error}',
    nameTaken: 'There\'s a workout called {name} already',
    superset: 'Make a superset',
    supersetSub: 'Lifts you do back to back, a set of each',
    supersetJoin: 'Join them',
    supersetCancel: 'Cancel',
    supersetLine: 'Superset',
    supersetLineRest: 'Superset · {rest}s rest after each round',
    supersetRest: 'Rest after each round (s)',
    supersetSplit: 'Split them up',
  ),
  history: CopyHistory(
    title: 'History',
    empty: 'No completed workouts yet',
    workouts: 'workouts',
    thisWeek: 'this week',
    untitled: 'Workout',
    sets: '{n} sets',
    withPartners: 'with {names}',
    twoNames: '{a} & {b}',
    friends: 'friends',
    today: 'Today',
    yesterday: 'Yesterday',
    daysAgo: '{days} days ago',
    lastWeek: 'Last week',
    filter: 'Filter',
    gymBros: 'Gym bros',
    workoutNames: 'Workouts',
    exercises: 'Exercises',
    searchExercises: 'Search exercises',
    clearFilters: 'Clear',
    showWorkouts: 'Show {n} workouts',
    showOne: 'Show 1 workout',
    someone: 'A gym bro',
    noneMatch: 'Nothing matches these filters.',
  ),
  lifts: CopyLifts(
    title: 'Lifts',
    workouts: 'workouts',
    lifted: '{unit} lifted',
    since: 'since {date}',
    noneInSpan: 'No lifts in the last {span}.',
    max: '1RM',
    best: 'Best',
    empty: 'No workout history yet',
    emptyBody: 'Finish a workout and your lifts show up here.',
    searchHint: 'Search lifts',
    all: 'All',
    trendUp: 'Going up',
    trendFlat: 'Stalled',
    showing: '{shown} of {total} lifts',
    clear: 'Clear',
    noneMatch: 'No lifts match these filters.',
    colLift: 'Lift',
    colNow: 'Now',
    colLast: 'Last',
  ),
  ago: CopyAgo(
    hours: '{n}h',
    days: '{n}d',
    weeks: '{n}w',
    months: '{n}m',
    years: '{n}y',
  ),
  body: CopyBody(
    title: 'Measure',
    record: 'Record new',
    weight: 'Weight',
    colName: 'Measure',
    colNow: 'Now',
    colChange: 'Change',
    colLast: 'Last',
    edit: 'Edit',
    measured: 'measured {date}',
    notMeasured: 'Not measured yet',
    sync: 'Sync from health data',
    synced: 'Synced body weight to {weight}',
    notInHealth: 'No body weight found in health data',
    syncFailed: 'Could not sync body weight',
    yoursNewer: 'Kept {weight}: it\'s newer than Health\'s',
    addHint: 'Waist, arms, body fat? Add your own when you record.',
    editTitle: 'Edit measurement',
    remove: 'Remove',
    removeTitle: 'Remove {name}?',
    removeBody: 'Every reading of it goes too.',
    cancel: 'Cancel',
    save: 'Save',
  ),
  bodyRecord: CopyBodyRecord(
    title: 'Record',
    save: 'Save',
    last: 'last {value}',
    add: 'Measure something else',
    addTitle: 'New measurement',
    name: 'Name',
    nameHint: 'eg. Waist',
    unit: 'Unit',
    unitHint: 'eg. cm',
    addConfirm: 'Add',
    failed: 'Couldn\'t save that: {error}',
  ),
  home: CopyHome(
    start: 'Start',
    emptyChip: 'Blank workout',
    otherChip: 'More',
    emptyTitle: 'Don\'t tell me what to do',
    emptyBody: 'I\'ll add exercises as I go.',
    deleteCancel: 'Cancel',
    noTemplates: 'No templates yet',
    noTemplatesBody:
        'A template is just a list of exercises. The app handles the sets, reps and weight.',
    createOne: 'Create one',
  ),
  workoutPage: CopyWorkoutPage(
    tabLog: 'Log',
    tabHeart: 'Heart',
    noHeartRate: 'No heart rate yet',
    noHeartRateBody:
        'Get the watch app and you can see how hard you are pumping your heart while schlifting.',
    openWatch: 'Open the watch app',
    openWatchShort: 'Open on watch',
    addExercise: 'Add exercise',
    weightAndReps: 'Weight and reps',
  ),
  startup: CopyStartup(
    exitTitle: 'Exit app?',
    exitBody: 'I\'ll miss you',
    exitCancel: 'Cancel',
    exitConfirm: 'Exit',
    failed: 'Could not finish startup',
    retry: 'Retry',
  ),
  huged: CopyHuged(
    title: '{year} Huged',
    whose: '{name}\'s',
    cardSub: 'You picked things up and put them down. We wrote it all down.',
    close: 'Close',
    back: 'Back',
    next: 'Next',
    cover: 'You picked things up and put them down. We wrote it all down.',
    coverGo: 'Go on then',
    times: 'You went to the gym {n} times.',
    timesOne: 'You went to the gym once.',
    hours: 'hours there',
    hoursOne: 'hour there',
    sets: 'sets',
    setsOne: 'set',
    gap:
        'Then {n} days of nothing. We don\'t need to talk about it. You came back, that\'s the main thing.',
    days:
        'That\'s {n} days of the year. What you did with the other {rest} is your business.',
    joined: 'You joined',
    weight: 'All up, you lifted',
    thing: 'That\'s {thing}. {joke}',
    things: CopyHugedThings(
      piano: CopyHugedThingsPiano(
        name: 'a grand piano',
        joke: 'You can\'t play it, but you can put it somewhere else.',
      ),
      cow: CopyHugedThingsCow(
        name: 'a cow',
        joke: 'The cow would like to know what the plan is from here.',
      ),
      hotTub: CopyHugedThingsHotTub(
        name: 'a hot tub with six people in it',
        joke: 'Nobody offered to get out.',
      ),
      elephant: CopyHugedThingsElephant(
        name: 'an elephant',
        joke: 'They never forget, so this is between you two now.',
      ),
      fishFinger: CopyHugedThingsFishFinger(
        name: 'a fish finger the size of a garage',
        joke: 'You\'d need so much sauce.',
      ),
      moai: CopyHugedThingsMoai(
        name: 'an Easter Island head',
        joke: 'He\'s not impressed, but he always looks like that.',
      ),
      stonehenge: CopyHugedThingsStonehenge(
        name: 'one of the big Stonehenge rocks',
        joke: 'It took them hundreds of people. Show-offs.',
      ),
      truck: CopyHugedThingsTruck(
        name: 'a full semi truck',
        joke: 'It was full of smaller trucks.',
      ),
      shuttle: CopyHugedThingsShuttle(
        name: 'a space shuttle',
        joke: 'They stopped making them, so please be careful.',
      ),
      blueWhale: CopyHugedThingsBlueWhale(
        name: 'a blue whale',
        joke: 'The biggest animal ever, and it did zero reps.',
      ),
      jumboJet: CopyHugedThingsJumboJet(
        name: 'a jumbo jet',
        joke: 'It was empty, so it barely counts.',
      ),
      spaceStation: CopyHugedThingsSpaceStation(
        name: 'the space station',
        joke: 'It already floats, so this was a bit unnecessary.',
      ),
      hundredElephants: CopyHugedThingsHundredElephants(
        name: 'a hundred elephants',
        joke: 'I drew ten. You get the idea.',
      ),
      tree: CopyHugedThingsTree(
        name: 'the biggest tree on Earth',
        joke: 'It\'s over 2,000 years old and this is its worst day.',
      ),
      pool: CopyHugedThingsPool(
        name: 'an Olympic swimming pool',
        joke: 'There\'s a guy in it. He says carry on.',
      ),
      chickens: CopyHugedThingsChickens(
        name: '{n} rotisserie chickens',
        joke: 'Your protein is probably fine.',
      ),
    ),
    favourite: 'Your favourite was {lifts}.',
    favouriteMost: 'They turned up to nearly everything.',
    favouriteSome: 'You did them in {n} of your {all} workouts.',
    favouriteAll: 'Every single time. Are you ok?',
    favouriteOne: 'We have questions about the other one.',
    favouriteFew: 'We have questions about the other {n}.',
    favouriteRest: 'The other {n} were for variety.',
    grew: 'Your {lift} got huge.',
    grewLittle: 'Your {lift} got bigger.',
    grewFromTo:
        '{from_reps} at {from} on {from_day}. {to_reps} at {to} by {to_day}.',
    reps: '{n} reps',
    repsOne: '{n} rep',
    bests: 'New best {n} times. {joke}',
    bestsOne: 'New best once. {joke}',
    bestsLegs: 'Your pants never stood a chance.',
    bestsRest: 'Your shirts never stood a chance.',
    heaviest: 'The heaviest you got.',
    heaviestSub: 'Your best set of each, in {unit}.',
    heaviestLeast: 'The {lift} is trying its best.',
    when: '{day}, {hour}. That\'s your time.',
    whenHour: '{hour}-ish {half}',
    whenHour24: '{hour}-ish',
    whenOf: '{n} of your {all} workouts started between {from} and {to}.',
    streak: 'Longest streak: {n} weeks in a row.',
    streakTwice: 'You did it twice.',
    streakTimes: 'You did it {n} times.',
    dayOnce: 'One {day} all year.',
    dayNever: 'Not one {day} all year.',
    yapped: 'You yapped for',
    yappedSub: 'That\'s only the resting you did after your rest was over.',
    lifting: 'Lifting',
    notLifting: 'Not lifting',
    yapLunch: 'Longest: {n} minutes, {day}. That\'s not a rest, that\'s lunch.',
    yapLongest: 'Longest: {n} minutes, {day}. Good chat, was it?',
    bro: 'Your main gym bro is {name}.',
    broTie: 'Your main gym bro is a tie. Awkward.',
    broSub: 'You trained together {n} times. Nobody else comes close.',
    broSubClose: 'You trained together {n} times. {name} is right behind them.',
    broSubOne: 'You trained together once. It\'s a start.',
    broTieBoth: '{names} both trained with you {n} times.',
    broTieBothOne: '{names} both trained with you once.',
    broTieAll: '{names} all trained with you {n} times.',
    broTieAllOne: '{names} all trained with you once.',
    broText: 'Somebody needs to text you first in January.',
    workouts: '{n} workouts',
    workoutsOne: '1 workout',
    plates: 'You earned some plates.',
    platesOne: 'You earned a plate.',
    platesSub: 'Can\'t load them on a bar, but still.',
    platesMore:
        'Can\'t load them on a bar, but still. There are {n} more on your page.',
    rowWorkouts: 'Workouts',
    rowHours: 'Hours there',
    rowFavourite: 'Favourite',
    rowGrew: '{lift} got bigger by',
    rowStreak: 'Longest streak',
    rowYapped: 'Yapped for',
    rowBros: 'Gym bros',
    rowBro: 'Gym bro',
    rowBest: 'Best {lift}',
    rowWeight: 'Lifted, all up',
    weeks: '{n} weeks',
    weightsShow: 'Show the weights too',
    weightsHide: 'Hide the weights',
    again: 'Watch it again',
    reminderTitle: '{year} Huged is finished',
    reminderBody: 'Your whole year in the gym. Even the yapping.',
  ),
  share: CopyShare(
    button: 'Share',
    title: 'Share',
    wordmark: 'Wordmark',
    bestSet: 'Best set',
    barbell: 'Barbell',
    stats: 'Stats',
    workout: 'Workout',
    recordChip: 'Best set tag',
    together: 'Together',
    numbers: 'Numbers',
    heartRate: 'Heart rate',
    muscles: 'Muscles',
    receipt: 'Receipt',
    records: 'Records',
    achievements: 'Achievements',
    achievementsOne: 'Achievement unlocked',
    fullWorkout: 'Full workout',
    badge: 'Medal',
    pills: 'Pills',
    edge: 'Edge',
    split: 'Time split',
    ring: 'Ring',
    yap: 'Yapping',
    stamp: 'Stamp',
    quote: 'Quote',
    yapLine: 'of {name} was yapping',
    yapSub: '{lifting} lifting, {yapping} yapping',
    cars: 'Cars',
    carsLead: 'I lifted',
    carsOne: '1 small car',
    carsMany: '{n} small cars',
    pianosOne: '1 grand piano',
    pianosMany: '{n} grand pianos',
    carsTotal: '{weight}, one set at a time',
    boarding: 'Boarding pass',
    passWarmup: 'Warm-up',
    passFlight: 'Flight',
    passDate: 'Date',
    passBoards: 'Boards',
    passBaggage: 'Baggage',
    facts: 'Workout facts',
    factsServings: 'sets per workout',
    factsServing: 'Serving size',
    factsAmount: 'Amount per serving',
    factsShare: '% of workout',
    factsExcuses: 'Excuses',
    factsNote:
        'Not a significant source of excuses. May contain traces of yapping.',
    strip: 'Time strip',
    showHeart: 'Heart rate',
    bpmUnit: 'BPM',
    showLifts: 'Show each lift',
    recordsOne: 'New record',
    recordsMany: 'New records',
    recordHeaviest: 'Heaviest',
    recordMax: 'Best estimated max',
    recordReps: 'Most reps',
    recordVolume: 'Most volume',
    recordWorkoutVolume: 'Most volume in a workout',
    recordWas: '(was {was})',
    recordTag: 'Record!',
    achievementTag: 'Achievement',
    cutout: 'Use \'Cutout\'',
    inkLight: 'White',
    inkDark: 'Black',
    inkPaper: 'Card',
    inkOrange: 'Orange',
    plateColours: 'Plate colours',
    showWeights: 'Show weights',
    showWarmups: 'Show warmups',
    showFigures: 'Show numbers',
    close: 'Close',
    options: 'Options',
    colour: 'Colour',
    align: 'Line up',
    alignLeft: 'Left',
    alignCenter: 'Centre',
    alignRight: 'Right',
    lift: 'Lift',
    save: 'Save',
    saved: 'Saved to your photos',
    plate: 'Plate',
    words: 'Words',
    video: 'Spinning video',
    videoSaved: 'Use Cutout on Insta Reels, it\'s sick',
    copy: 'Copy',
    more: 'More',
    file: 'Workout file',
    message: 'Trained with Schlift',
    failed: 'Couldn\'t share that. Try again.',
    record: 'New best',
    topSet: 'Top set',
    volume: 'Volume',
    time: 'Time',
    sets: 'Sets',
    reps: 'Reps',
    kcal: 'kcal',
    minutes: 'min',
    avgHr: 'Avg heart rate',
    avgBpm: 'Avg bpm',
    maxHr: 'Max',
    musclesWorked: 'Muscles worked',
    setsUnit: 'sets',
    repsUnit: 'reps',
    withNames: 'with {names}',
    and: 'and',
    total: 'Total',
    thanks: 'Thank you for schlifting',
    weekdays: 'Mon Tue Wed Thu Fri Sat Sun',
    months: 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
  ),
  summary: CopySummary(
    title: 'Workout summary',
    loadFailed: 'Failed to load workout summary.',
    retry: 'Retry',
    duration: 'Duration',
    kcal: '{kcal} kcal',
    heartFigures: 'avg {avg} · max {max} · min {min}',
    total: 'total',
    setsCount: '{n} sets',
    shareRecord: 'Share this record',
    shareAchievement: 'Share this achievement',
  ),
  settings: CopySettings(
    title: 'Settings',
    personalise: 'Personalise',
    account: 'Account',
    behind: 'Behind the scenes',
    weightUnit: 'Weight unit',
    pounds: 'Pounds (🦅)',
    poundsSub: 'Standard US gym loading',
    kilograms: 'Kilograms (🌍)',
    kilogramsSub: 'Standard international gym loading',
    barbell: 'Barbell weight',
    body: 'Body',
    bodySub: 'Who you see in your muscles and exercise guides',
    plateColours: 'Plate colours',
    plateColoursSub: 'Assign colours to plate weights',
    sync: 'Sync',
    syncUpToDate: 'Up to date',
    syncSending: 'Sending {n} changes',
    syncOffline: 'Offline, nothing waiting',
    syncOfflineWaiting: 'Offline, {n} changes waiting',
    passkeys: 'Passkeys',
    passkeysSub: 'Manage your login credentials',
    importExportSub: 'Your training in and out, as a file or from another app',
    sound: 'Pick sound',
    soundSub: 'Choose notification sound',
    tapFeel: 'Tap feel',
    tapFeelSub: 'The buzz when you tap a set',
    debug: 'Debug',
    debugSub: 'Notification debugging',
    logs: 'App Logs',
    logsSub: 'View and share diagnostic logs',
    buildInfo: 'Build info',
    buildInfoSub: 'Version, device, and watch details',
  ),
  program: CopyProgram(
    title: 'Programme',
    setBy: 'Set by {author}',
    setOn: 'on {date} at {time}',
    builtin: 'The built-in rules',
    currentHeading: 'Current',
    export: 'Export',
    authorApp: 'you, in the app',
    authorBuiltin: 'Schlift',
    authorAssistant: 'your assistant',
    historyRow: 'History',
    historyRowSub: 'Every programme you\'ve had, and a way back to one',
    historyHeading: 'Earlier programmes',
    historyEmpty: 'None yet.',
    reset: 'Back to the built-in rules',
    resetTitle: 'Back to the built-in rules?',
    resetBody:
        'Your workouts stay. How each lift progresses goes back to Schlift\'s own rules.',
    resetConfirm: 'Reset',
    resetFailed: 'Couldn\'t reset the programme.',
    copy: 'Copy',
    current: 'In use now',
    use: 'Go back to these rules',
    useTitle: 'Go back to these rules?',
    useBody:
        'Your workouts stay as they are. How each lift progresses goes back to this programme\'s rules.',
    useConfirm: 'Go back',
    useFailed: 'Couldn\'t go back to it.',
    loadFailed: 'Couldn\'t open it.',
  ),
  profileMarker: CopyProfileMarker(
    title: 'Profile Marker',
    heading: 'Which emoji do you identify as',
    body:
        'I liked your old emoji, but if you want to change it you can do it here',
    refresh: 'These ones suck',
    save: 'Save',
    saveFailed: 'Couldn\'t save your marker. Try again.',
    unsavedTitle: 'Unsaved changes',
    unsavedBody:
        'You put so much work into making changes, are you sure you want to discard them?',
    unsavedDiscard: 'Discard',
    unsavedKeep: 'Keep editing',
  ),
  passkeys: CopyPasskeys(
    title: 'Passkeys',
    none: 'No passkeys found',
    add: 'Add passkey',
    unnamed: 'Passkey {n}',
    added: 'Added {date}',
    transportInternal: 'This device',
    transportUsb: 'USB',
    transportNfc: 'NFC',
    transportBle: 'Bluetooth',
    transportHybrid: 'Phone/Tablet',
    onlyOne:
        'You have one passkey. Add a second in a different password manager, so losing one doesn\'t lock you out.',
    loadFailed: 'Failed to load passkeys',
    deleteFailed: 'Failed to delete passkey',
    deleteTitle: 'Delete Passkey',
    deleteWarning:
        'Make sure you have one of the remaining passkeys before deleting anything. If you don\'t have a valid passkey you cannot recover your account. Your other devices will need to sign in again.',
    deleteBody: 'Are you sure? This cannot be undone.',
    deleteCancel: 'Cancel',
    deleteConfirm: 'Delete',
  ),
  addPasskey: CopyAddPasskey(
    title: 'Add Passkey',
    unlockBody: 'Reauthenticate so I know it\'s really you (security rizz).',
    unlockButton: 'Unlock',
    body: 'Give this passkey a name so you can recognize it later.',
    name: 'Name',
    nameHint: 'e.g. Work Phone',
    nameRequired: 'Name is required.',
    submit: 'Add passkey',
    adding: 'Adding...',
    mistakes:
        'Your device is special and our passkey instructions were too vague, leading to it not saving your passkey properly to your account. That\'s fixed now, add a new passkey below and we can pretend this never happened.',
  ),
  plateColours: CopyPlateColours(
    title: 'Plate colours',
    red: 'Red',
    blue: 'Blue',
    green: 'Green',
    yellow: 'Yellow',
    amber: 'Amber',
    orange: 'Orange',
    purple: 'Purple',
    pink: 'Pink',
    teal: 'Teal',
    white: 'White',
    lightGrey: 'Light Grey',
    grey: 'Grey',
    darkGrey: 'Dark Grey',
    black: 'Black',
    brown: 'Brown',
    custom: 'Custom',
  ),
  learn: CopyLearn(
    heading: 'How it works',
    tutorial: 'Tutorial',
    tutorialSub: 'The walkthrough again',
    workoutTutorial: 'Workout tutorial',
    workoutTutorialSub: 'Tapping, missing and being sad about it',
    maths: 'Calorie maths',
    mathsSub: 'How burn is worked out',
  ),
  maths: CopyMaths(
    title: 'Calorie maths',
    estimationLabel: 'Calorie estimation',
    estimationTitle: 'How we estimate calories burned',
    estimationBody:
        'We use the MET (Metabolic Equivalent of Task) formula from the 2011 Compendium of Physical Activities (Ainsworth et al., Med Sci Sports Exerc 43(8):1575–81). Traditional strength training has a MET value of 3.5.',
    formulaLabel: 'Formula',
    formula: 'calories = MET × 3.5 × weight_kg × minutes ÷ 200',
    termMet: '3.5 (traditional strength training)',
    termConstant: 'ml O₂ per kg per min at 1 MET (standard constant)',
    termWeight: 'your bodyweight in kilograms',
    termMinutes: 'total workout duration',
    termDivisor: 'converts ml O₂/min to kcal/min (5 kcal/L O₂ ÷ 1000 × 40)',
    yourEstimateLabel: 'Your estimate',
    example: 'Example: {min} min session',
    exampleResult: '≈ {kcal} kcal',
    activeNote:
        'Saved to Health as {kcal} kcal active: the 1 MET you\'d burn at rest anyway isn\'t counted twice.',
    noWeight:
        'Record your weight in Measure to get a personalised calorie estimate.',
    tonnageLabel: 'What about tonnage?',
    tonnageTitle: 'Volume and calorie burn',
    tonnageBody:
        'Tonnage (sets × reps × weight lifted) does predict calorie expenditure during strength training. A 2006 study by Haddock & Wilkin (Int J Sports Med 27(2):143–8) found that 3-set protocols burned ~2.8× more calories than 1-set protocols of the same exercise.\n\nHowever, when normalised per minute of actual exercise time, calorie rate is roughly constant, meaning total duration already captures most of the tonnage effect. More volume → longer sessions → more calories, which the MET × duration formula handles automatically.\n\nA 2020 regression study found that session time and volume load together explained ~61% of energy expenditure variance (R² = 0.61). The remaining 39% is individual variation in rest periods, exercise selection, and body composition that no formula can capture without direct measurement.',
    musclesLabel: 'Muscles',
    musclesTitle: 'How much an exercise works each muscle',
    musclesBody:
        'That\'s our judgement, not a measurement. Change it on the exercise if you disagree.',
    accuracyLabel: 'Accuracy',
    accuracyTitle: 'Why this is an estimate',
    accuracyBody:
        'Resistance training has a large anaerobic component (up to 40% of total energy expenditure) that standard indirect calorimetry cannot fully capture, and no phone app can measure it at all. A 2024 systematic review (PMC11393209) found no gold-standard method for resistance training energy expenditure. The MET formula gives a reasonable population-average estimate, accurate to perhaps ±25% for any individual session.\n\nIf no bodyweight is set, we fall back to a flat 5 kcal/min, roughly the midpoint of the 4–10 kcal/min range observed across studies.',
    referencesLabel: 'References',
    references: [
      'Ainsworth BE et al. (2011). 2011 Compendium of Physical Activities: A Second Update of Codes and MET Values. Med Sci Sports Exerc, 43(8):1575–81.',
      'Haddock CK & Wilkin LD (2006). Resistance training volume and post exercise energy expenditure. Int J Sports Med, 27(2):143–8.',
      'Dinyer-McNeely TK et al. (2024). Methods to Assess Energy Expenditure of Resistance Exercise: A Systematic Scoping Review. PMC11393209.',
    ],
  ),
  motivation: CopyMotivation(
    button: 'Motivation',
    title: 'Motivation',
    close: 'Thanks',
    by: '- {name}',
    suggest: 'Suggest motivational thing',
    quotesBy: 'brend',
    quotes: [
      'lift more weight and you will become more huge.',
      'people will like you more if you lift more weight',
      'people who lift less weight are ok but people who lift more weight are nice.',
      'if you can\'t lift the weight, then try harder so that you can lift that weight.',
      'don\'t think of the weight as heavy, think of it as light, and then lift it',
      'to err is human, to lift is divine.',
      'you don\'t need this motivation, you are strong and motivation comes from within (sick meta motivation)',
      'if you lift you will likely become stronger, which will lead to you being able to lift more, which will lead to you being stronger, etc you get it.',
      'lifting is the only thing you\'re allowed to do in prison (uncited). you are likely not in prison, but you\'re still allowed to lift. that is nice.',
      'keep on lifting, i think you\'re really good at it (app riz)',
      'your butt looks really good when you lift',
      'the pump you feel while lifting is the same pump that Arnie feels while lifting',
      'you don\'t need therapy, you need to lift, eat well, and sleep well (not a funny one, actual thought i have)',
      'if runners get marathons, then lifters should get something. and not like the one where that lady pooped her pants, something less cringe. not motivation, just a thought.',
    ],
  ),
  quotes: CopyQuotes(
    title: 'Suggest Motivations',
    newQuote: 'Suggest',
    newTitle: 'What you got',
    none: 'Nothing yet. Say something motivational? Tap Suggest.',
    loadFailed: 'Couldn\'t load your motivations. Pull down to try again.',
    about: '{date} · {state}',
    waiting: 'Waiting to be judged',
    accepted: 'It\'s in',
    declined: 'Didn\'t make it',
    label: 'Something motivational',
    hint: 'eg. lift more weight and you will become more huge.',
    note:
        'If I think this is motivational it will be shown to people during their workouts, with your username under it. You will be famous.',
    send: 'Suggest it',
    failed: 'Couldn\'t send it: {error}',
    thanks:
        'Thankyou for the motivation. If it\'s good it goes in, with your name on it. If it isn\'t I will judge you.',
    done: 'Done',
  ),
  workoutStatus: CopyWorkoutStatus(
    title: '{stage} · {exercise}',
    body: '{set} · {position}',
    short: CopyWorkoutStatusShort(
      ready: 'Ready',
      lifting: 'Lift',
      resting: 'Rest',
      yapping: 'Yap',
    ),
    glyph: CopyWorkoutStatusGlyph(
      ready: '',
      lifting: 'L',
      resting: 'R',
      yapping: 'Y',
    ),
  ),
  appIcon: CopyAppIcon(
    title: 'App icon',
    settingsSub: 'unnecessary feature tbh',
    ready: 'orange is the best colour',
    lifting: 'do you even lift bro',
    resting: 'rest when you\'re dead',
    yapping: 'the yapper - the point of all this',
    prideName: 'Pride',
    pride: 'for Kenneth',
    use: 'Use this icon',
    inUse: 'This is your icon',
  ),
  exerciseLog: CopyExerciseLog(
    row: 'Log',
    title: '{lift} log',
    lifts: 'Lifts',
    notes: 'Notes',
    empty: 'Nothing here yet.',
  ),
  liftInfo: CopyLiftInfo(
    open: 'How to do it',
    none: 'No form notes for this lift yet. Add some by editing it.',
    noWords: 'No notes on this one yet. Add some by editing it.',
    hidden: '{muscles}: hidden under the muscles lit here.',
    deep: '{muscle} (deep)',
    others: 'Other ways to do it',
    othersSub: '{name} + {n} more',
    twin: 'Schlift has this one too',
    twinSub: 'Move yours into it',
    twinTitle: 'Move yours into Schlift\'s {name}?',
    twinBody:
        'Every workout with yours counts for Schlift\'s from now on: its sets, progress and history. Yours leaves your exercises.',
    twinConfirm: 'Move it',
    twinCancel: 'Cancel',
    noPicture: 'Couldn\'t draw this one.',
    works: '{exercise}. Works {main}.',
    worksHelped: '{exercise}. Works {main}, helped by {helps}.',
    joined: '{first} and {last}',
  ),
  changes: CopyChanges(
    homeFrom: 'From {user}:',
    moreLine: ' + {n} more',
    programChanged: 'Programme changes',
    pageTitle: 'Waiting changes',
    headingWorkout: 'Workout update suggestion',
    headingProgram: 'Programme update suggestion',
    headingSetWeight: 'Next weight suggestion',
    headingBodyWeight: 'Body weight suggestion',
    headingPhase: 'Programme phase suggestion',
    headingDiscard: 'Delete workout suggestion',
    headingSort: 'Matching exercise suggestion',
    headingExercise: 'New exercise suggestion',
    headingExerciseUpdate: 'Exercise update suggestion',
    headingExerciseRemove: 'Remove exercise suggestion',
    headingGroups: 'Muscle group suggestion',
    headingOther: 'Update suggestion',
    partWorkout: 'This workout',
    partAlways: 'From now on',
    partIn: 'From now on, in {workout}',
    from: 'From: {who}',
    senderVia: '{name}\'s {via}',
    senderYours: 'your {via}',
    deny: 'Deny',
    accept: 'Accept',
    dismiss: 'Dismiss',
    answerFailed: 'Couldn\'t answer that: {error}',
    nothingNew: 'Your next workouts stay the same with this.',
    heldByPhase:
        'Your next workouts stay the same with this: the {phase} phase sets its own numbers.',
    programMoved:
        'Your programme has changed since this was sent. Accepting replaces those changes.',
    discarded: 'Deleted',
    week: 'Your week',
    was: 'Was: {before}',
    workoutAdded: 'New',
    workoutChanged: 'Changed',
    workoutRemoved: 'Removed',
    made: '{name}: new',
    members: 'Muscles',
    target: 'Target',
    targetValue: '{low}–{high} sets a week for each muscle',
    onHome: 'On Home',
    order: 'Another order',
    equipment: 'Equipment',
    words: 'How to do it',
    wordsChanged: 'Changed',
    similar: 'You already have {name}, which works much the same muscles.',
    countsPast: 'Sets you\'ve already done count this way too.',
    exerciseTaken: 'You already have an exercise called that.',
    groupTaken: 'You already have a group called that.',
    gone: 'That\'s not there any more.',
    ruleNewLift: 'New to you',
    ruleRest: 'Rest {before} → {after}',
    ruleOther: 'Other settings changed',
    numberLine: '{before} → {after}',
    ruleEstimatedMax: 'Weight follows your estimated max',
    ruleFixed: '{sets}×{reps} at {weight}, every time',
    ruleLinear: '{reps} reps a set; hit them all and it adds {step}',
    rulePercentOfMax: '{sets}×{reps} at {percent} of your max',
    ruleDouble: '{low}–{high} reps; {high} on every set adds {step}',
    ruleCycle: 'Works through {n} steps, then starts over',
    ruleFormula: 'A custom formula',
    ruleStepDefault: 'the smallest jump',
    ruleDeload: '{n} misses in a row takes it back to {pct}%',
    ruleScheme: 'Sets laid out as {scheme}',
    ruleAnswers: 'How was that? {answers}',
    ruleHint: 'Hint: {hint}',
    ruleHintGone: 'No hint',
  ),
  connectAi: CopyConnectAi(
    title: 'Connect AI',
    peasant: 'Dawg, don\'t do this by hand like a peasant. Just let AI do it.',
    peasantButton: 'Connect AI',
    dismiss: 'Put this away',
    assistantsBody:
        'Everything in the app can be configured by an agent. They can research the latest bro science and set up a programme, adapting it to your exact hopes and dreams.',
    assistantsEmpty: 'None connected.',
    assistantsOffline: 'Can\'t reach the server to list them.',
    lastUsed: 'Last used {date}',
    neverUsed: 'Not used yet',
    revoke: 'Revoke',
    revokeFailed: 'Couldn\'t revoke it.',
  ),
  rules: CopyRules(
    programRow: 'Exercise rules',
    programRowSub: 'Sets, reps, rest and how each exercise progresses',
    homeRow: 'Programme rules',
    homeRowSub:
        'Picking your next workout, your week, deloads, weekly sets, recovery',
    save: 'Save',
    failed: 'Couldn\'t save: {error}',
    problem: '{path}: {message}',
    liftsEmpty: 'No lifts in your workouts yet.',
    liftOverride: 'Your own weight',
    liftOverrideSub: 'Set this lift\'s next sets yourself',
    progressionHeading: 'How it progresses',
    kindEstimatedMax: 'Follows your estimated max',
    kindEstimatedMaxSub:
        'Stays at a weight while your max covers more reps in the range, then goes up a step',
    kindLinear: 'Linear',
    kindLinearSub: 'Same reps every time; hit them all and it goes up',
    kindDouble: 'Double progression',
    kindDoubleSub:
        'Reps climb to the top of the range, then the weight goes up and reps reset',
    kindPercentOfMax: 'Share of your max',
    kindPercentOfMaxSub:
        'A set share of your estimated max; it only moves the max when you beat it',
    kindCycle: 'Cycle',
    kindCycleSub: 'Rotates through steps, each a share of your max',
    kindFixed: 'Fixed',
    kindFixedSub: 'The same numbers every time',
    kindFormula: 'Custom formula',
    kindFormulaSub: 'Written by an AI. Ask it to change this one.',
    sets: 'Sets',
    reps: 'Reps',
    repLow: 'Fewest reps',
    repHigh: 'Most reps',
    repStep: 'Reps added each time',
    increment: 'Jump ({unit}, 0 = smallest)',
    weight: 'Weight ({unit})',
    deloadAfter: 'Misses before dropping back (0 = never)',
    deloadTo: 'Drop back to (%)',
    cycleStep: 'Step {n}',
    cycleFraction: 'Of your max (%)',
    addStep: 'Add a step',
    removeStep: 'Remove',
    rest: 'Rest between sets',
    warmups: 'Warmup sets first',
    schemeHeading: 'Set layout',
    lineSets: 'Sets',
    lineReps: 'Reps',
    lineRest: 'Rest',
    lineWarmups: 'Warmups',
    lineProgression: 'Progression',
    lineScheme: 'Layout',
    lineAnswers: 'Answers',
    lineHint: 'Hint',
    answersHeading: 'How was that?',
    answersAsk: 'Ask after the last set',
    answersNote:
        'How many steps to go up next time for each answer. 1 is the usual step, 0 stays the same.',
    answersOff: 'Not asked',
    hintTitle: 'Hint',
    hintExample: 'e.g. Aim to leave 2 reps in the tank',
    schemeOwn: 'This lift\'s own layout',
    schemeEdit: 'Edit the steps',
    settingsDefaultsTitle: 'Programme default',
    shortLinear: 'Linear +{step}',
    shortDouble: 'Double +{step}',
    shortPercentOfMax: '{pct} of max',
    shortFixed: 'Fixed {weight}',
    shortCycle: 'Cycle, {n} steps',
    shortEstimatedMax: 'From max',
    useLevel: 'Make it the same as {level} ({value})',
    settingsLine: '{sets}×{reps} · {rest} rest',
    levelDefaults: 'Programme default',
    levelLift: '{lift} default',
    levelPhase: '{phase} default',
    levelPhaseLift: '{lift} in {phase}',
    levelWorkout: '{lift} in {workout}',
    versionUsual: 'Default',
    configTitle: 'Exercise rules',
    headLift: 'Lift',
    on: 'On',
    off: 'Off',
    deloadWeeks: 'Deload lasts',
    deloadScale: 'Deload weights',
    tempo: 'e.g. 3-1-1',
    lineTempo: 'Tempo',
    linePerSide: 'Per side',
    none: 'None',
    stepsTitle: 'Set layout',
    stepKind: 'Kind',
    roleWorking: 'Working',
    roleTop: 'Top set',
    roleBackoff: 'Back-off',
    roleDrop: 'Drop set',
    roleMini: 'Mini set',
    roleAmrap: 'As many as you can',
    roleWorkingMany: 'Working sets',
    roleTopMany: 'Top sets',
    roleBackoffMany: 'Back-offs',
    roleAmrapMany: 'As many as you can',
    schemeStraight: 'Straight sets',
    schemeNames: CopyRulesSchemeNames(
      straight: 'Straight sets',
      topBackoff: 'Top set and back-offs',
      plusSet: 'Plus set (5/3/1)',
      pyramid: 'Pyramid',
      dropFinish: 'Drop-set finisher',
      myo: 'Myo-reps',
      cluster: 'Clusters',
      emom: 'EMOM',
    ),
    count: 'How many',
    countRest: 'The rest of the sets',
    stepReps: 'Reps (0 = the rule\'s)',
    fraction: 'Weight (% of the working weight)',
    stepRest: 'Rest after (s, 0 = usual)',
    every: 'EMOM, starts every (s, 0 = off)',
    nextHeading: 'Next workout',
    nextTitle: 'How Home picks your workout',
    nextVolume: 'What your muscles need most',
    nextVolumeSub:
        'The workout whose rested muscles are furthest behind this week',
    nextSequence: 'In order',
    nextSequenceSub: 'Your favourites in order, round and round',
    nextSchedule: 'By day of the week',
    nextScheduleSub: 'The workout set for today',
    restHours: 'Between workouts',
    restHoursValue: '{hours}h',
    scheduleRest: 'Rest',
    targetsRow: '{low}–{high} a week',
    targetLow: 'Fewest sets a week',
    targetHigh: 'Most sets a week',
    recoveryDefault: 'Muscle recovery',
    days: [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ],
  ),
  phases: CopyPhases(
    now: 'Now',
    row: 'Phases',
    rowNone: 'None: every week the same',
    title: 'Phases',
    none:
        'No phases. Add some to change your training every few weeks, like four weeks of volume, three of strength, then a lighter week.',
    add: 'Add a phase',
    newName: 'New phase',
    week: '{n} week',
    weeks: '{n} weeks',
    line: '{phase} · week {week} of {weeks}',
    lineThen: '{line}, then {next}',
    deloadNow: 'Deload now',
    deloadNowSub: '{weeks} week at {pct}%, then back where you were',
    name: 'Name',
    weeksLabel: 'Weeks',
    scaleLabel: 'Weight',
    start: 'Start this phase now',
    startSub: 'Your phases carry on from here',
    remove: 'Remove this phase',
    removeTitle: 'Remove {name}?',
    removeBody: 'Its settings go with it.',
    removeConfirm: 'Remove',
    removeCancel: 'Keep it',
  ),
  unsaved: CopyUnsaved(
    title: 'Leave without saving?',
    body: 'Your changes here will be lost.',
    stay: 'Keep editing',
    leave: 'Leave',
  ),
  workouts: CopyWorkouts(
    row: 'Workouts',
    rowSub: 'Each workout as it runs now, and where every number comes from',
    title: 'Workouts',
    notInRotation: 'not a favourite',
    minutes: 'About {n} min',
    from: 'From {source}',
    change: 'Change it there',
    prose:
        '{sets} sets of {reps}, {rest} rest between, {warmups}. Moves {progression}, {scheme}.',
    proseOne: '{sets} set of {reps}, {warmups}. Moves {progression}, {scheme}.',
    proseWarm: 'warmups first',
    proseCold: 'no warmups',
  ),
  muscles: CopyMuscles(
    row: 'Muscles',
    showFace: 'Your emoji on the body',
    figureM: 'M',
    figureF: 'F',
    rowSub: 'Which muscles count, their weekly targets and recovery',
    title: 'Your muscles',
    trackedSub: '{low}–{high} sets a week · {hours}h to recover',
    untrackedSub: 'Not counted on Home · {hours}h to recover',
    add: 'Add a muscle',
    newTitle: 'New muscle',
    name: 'Name',
    shortName: 'Short name',
    region: 'Body part',
    regions: CopyMusclesRegions(
      chest: 'Chest',
      back: 'Back',
      shoulders: 'Shoulders',
      arms: 'Arms',
      legs: 'Legs',
      glutes: 'Ass',
      core: 'Core',
    ),
    tracked: 'Counts',
    trackedDetail: 'For Home and planning',
    weeklySets: 'Weekly sets',
    programmeDefault: 'Default',
    useProgramme: 'Use the programme\'s: {value}',
    targetLow: 'Fewest sets a week',
    targetHigh: 'Most sets a week',
    recovery: 'Recovery',
    recoveryHours: 'Hours to recover',
    lifts: 'Exercises',
    liftsHeading: 'Exercises that train it',
    liftsNone:
        'No exercise trains it yet. Edit an exercise to have it count here.',
    liftShare: '{sets} of a set',
    remove: 'Remove this muscle',
    removeBlocked:
        'Lifts still train it. Take it off them first, or stop counting it.',
    nameNeeded: 'Give it a name',
  ),
  exerciseEditor: CopyExerciseEditor(
    newTitle: 'New exercise',
    editTitle: 'Edit exercise',
    newButton: 'New exercise',
    editButton: 'Edit',
    name: 'Name',
    shortName: 'Short name',
    description: 'How to do it',
    form: 'Good form',
    equipment: 'Equipment',
    equipmentNames: CopyExerciseEditorEquipmentNames(
      barbell: 'Barbell',
      dumbbell: 'Dumbbell',
      machine: 'Machine',
      cable: 'Cable',
      bodyweight: 'Bodyweight',
      band: 'Band',
    ),
    measure: 'Counted in',
    measureNames: CopyExerciseEditorMeasureNames(
      reps: 'Reps',
      seconds: 'Seconds',
      metres: 'Metres',
    ),
    perSide: 'Per side',
    perSideDetail: 'The number is for each side',
    oneDumbbell: 'One dumbbell',
    likeHeading: 'Done like',
    muscles: 'Muscles',
    musclesHeading: 'What one set counts',
    musclesHint:
        'A whole set for the muscle it\'s for, a share for the ones that help. At most 1 each.',
    addMuscle: 'Add a muscle',
    removeMuscle: 'Take this muscle off',
    musclesNeeded: 'Give it at least one muscle',
    nameNeeded: 'Give it a name',
    whatItIs: 'What it is',
    howTo: 'How to do it',
    worksHeading: 'What it works',
    worksHint: 'Tick what it works. A fair guess is fine.',
    worksPast: 'Sets you\'ve already done count this way too.',
    tickOne: 'Tick at least one muscle',
    musclesPrompt: 'Tick some',
    optional: 'Optional',
    bothNeeded: 'Give it a name and tick at least one muscle',
    tickMore: 'At least one has to be Main or Helps',
    nameTaken: 'You already have one called that.',
    exists: 'There\'s already an exercise called {name}',
    existsUse: 'Use that one',
    schlifts: 'Back to Schlift\'s',
    remove: 'Remove this exercise',
    removeTitle: 'Remove {name}?',
    removeBody:
        'You\'ve never done it and it\'s in no workout, so nothing else changes.',
    removeConfirm: 'Remove',
    cancel: 'Cancel',
    hasHistory: 'You\'ve done this one, so it has to stay.',
    failed: 'Couldn\'t save that. Check it and try again.',
  ),
  muscleTicks: CopyMuscleTicks(
    amounts: CopyMuscleTicksAmounts(
      main: 'Main',
      helps: 'Helps',
      bit: 'A bit',
      none: 'None',
    ),
    amountsSub: CopyMuscleTicksAmountsSub(
      main: 'A whole set',
      helps: 'Half a set',
      bit: 'A quarter of a set',
    ),
    worked: '{amount}: {muscles}',
    mixed: 'Mixed',
    other: 'Other muscles',
    deep: 'Too deep to see',
    open: 'Show the muscles in {name}',
    close: 'Hide the muscles in {name}',
  ),
  muscleGroups: CopyMuscleGroups(
    title: 'Muscle groups',
    hint: 'Drag to change the order, or to take one off Home.',
    onHome: 'On Home',
    offHome: 'Not on Home',
    dropHere: 'Drag a group here',
    groupSub: '{low}–{high} sets each · {n} muscles',
    groupSubOne: '{low}–{high} sets · 1 muscle',
    offSub: '{n} muscles',
    offSubOne: '1 muscle',
    add: 'New group',
    newTitle: 'New group',
    members: 'Muscles',
    membersTitle: 'What\'s in it',
    membersHint: 'Tick what counts for it.',
    membersNeeded: 'Tick at least one muscle',
    onHomeDetail: 'The next workout aims for it',
    targetLow: 'Fewest sets a week for each muscle',
    targetHigh: 'Most sets a week for each muscle',
    targetNote: 'The group is full once every muscle in it gets the fewest.',
    standard: 'Back to the standard one',
    reset: 'Back to the standard groups',
    resetTitle: 'Back to the standard groups?',
    resetBody:
        'Groups you made go, and the rest get their usual muscles and targets back. Your exercises and history don\'t change.',
    resetConfirm: 'Reset',
    remove: 'Remove this group',
    removeTitle: 'Remove {name}?',
    removeBody: 'Your exercises and history don\'t change.',
    removeConfirm: 'Remove',
    cancel: 'Cancel',
    nameTaken: 'You already have a group called that.',
    failed: 'Couldn\'t save that. Check it and try again.',
    removedElsewhere:
        'This group was just removed, so your changes can\'t be saved.',
    ofTarget: 'of {n} sets for each muscle, last 7 days',
    recovering: 'until recovered',
    each: 'Muscle by muscle',
    how:
        '{group} is full once every muscle here gets {n} sets. Big muscles count for more, and extra sets on one don\'t cover for another.',
    howOne: '{group} is full once this gets {n} sets.',
    from: 'Where it came from',
    fromSets: '{n} sets',
    fromSetsOne: '1 set',
    nothing: 'Nothing in the last 7 days.',
    allDeep: 'These sit too deep to see on the figure.',
    edit: 'Edit group',
  ),
  musclePage: CopyMusclePage(
    title: 'Last 7 days',
    edit: 'Edit groups',
    worked: 'Worked',
    recovering: 'Recovering',
    noGroups: 'No groups on Home.',
    rested: 'Rested',
    figure: 'Your muscles, last 7 days',
    legendNone: 'No sets',
    legendFull: '{n} sets',
    legendRested: 'Rested',
    legendTrained: 'Just trained',
  ),
  credits: CopyCredits(
    title: 'Credits',
    rowSub: 'Whose work the app is built on',
    figure: 'The figure',
    figureBy:
        'human-muscle-rig © 2026 Robin Neubauer, licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Adapted from BodyParts3D, © The Database Center for Life Science licensed under CC Attribution 4.0 International (https://dbarchive.biosciencedbc.jp/en/bodyparts3d/).',
    figureChanged: 'Changed: simplified, blended and animated by Schlift.',
  ),
  appImport: CopyAppImport(
    title: 'Import history',
    reading: 'Reading the file…',
    summary: '{source}: {workouts} workouts and {sets} sets, {from} to {to}',
    already: '{n} workouts you have already are left out.',
    nothingNew: 'Every workout in this file is here already.',
    unitHeading: 'Weights: {unit}',
    unitTitle: 'The file\'s weights',
    unitLb: 'Pounds',
    unitKg: 'Kilograms',
    unitStated: '{unit} (the file says)',
    unitHeaviest: 'Heaviest set: {exercise} {weight} × {reps}',
    exercisesHeading: 'Its exercises',
    exercisesHint:
        'Each one as one of your lifts, a new lift of your own, or left out.',
    exerciseSub: '{sessions} workouts · {sets} sets',
    asLift: 'As {lift}',
    asNew: 'New: {lift}',
    leftOut: 'Left out',
    chooseNew: 'A new lift of my own',
    chooseSkip: 'Leave it out',
    chooseOther: 'One of my lifts…',
    pickLift: 'Which of your lifts',
    noAchievements:
        'Imported workouts don\'t count towards achievements. Every workout you do in the app does.',
    problemsHeading: 'Lines it couldn\'t read',
    import: 'Import',
    importing: 'Importing…',
    done: 'Brought in {workouts} workouts and {sets} sets.',
    failed: 'Couldn\'t import it: {error}',
    notText: 'That file isn\'t text. Pick the CSV the other app exported.',
  ),
  next: CopyNext(
    scheduleTitle: 'Schedule',
    why: CopyNextWhy(
      whenHeading: 'When',
      dueByVolume:
          'Due once the muscles its first lift trains have recovered, and no sooner than your rest between workouts.',
      dueInOrder:
          'Next in your favourites\' order, due a rest after your last workout started.',
      dueByDay: 'Due on its day of the week.',
      pickedHeading: 'Why',
      behindHeading: 'Behind',
      recoveringHeading: 'Recovering',
      setsOfTarget: '{standing} sets',
      hoursLeft: '{hours}h left',
      kinds: CopyNextWhyKinds(
        estimatedMax: 'estimated max',
        linear: 'linear',
        double: 'double progression',
        fixed: 'fixed',
        cycle: 'cycle',
        percentOfMax: 'share of max',
        formula: 'formula',
      ),
    ),
    lift: CopyNextLift(history: 'History'),
    previousMonth: 'Previous month',
    nextMonth: 'Next month',
    months: [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ],
    done: 'Done',
    planned: 'Planned',
    nothingOnDay: 'Nothing this day',
    bodyLoad: 'Last 7 day load',
    editMuscles: 'Edit muscles',
    legend: CopyNextLegend(
      none: 'No sets',
      target: 'Top of target',
      recovering: 'Recovering',
    ),
    dueNow: 'Due now',
    tomorrow: 'Tomorrow',
    nothing: 'No favourites yet',
    daysShort: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    reminderTitle: '{workout} is due',
    reminderBody: 'Time to schlift.',
  ),
);
