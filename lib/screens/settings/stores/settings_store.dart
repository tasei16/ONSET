import 'dart:ui' show Locale;

import 'package:json_annotation/json_annotation.dart';
import 'package:mobx/mobx.dart';
import 'package:onset/screens/channel/chat/stores/chat_tabs_store.dart';
import 'package:onset/screens/channel/video/captions.dart';

part 'settings_store.g.dart';

/// The version of the "Share crash logs and analytics" consent. Settings
/// saved below it carry no choice the viewer made, and the setting is turned
/// off when they load (see [SettingsStore.telemetryConsentVersion]).
const kTelemetryConsentVersion = 1;

/// The version of the one-time language question. Settings saved below it
/// were saved by a build that never asked: Home asks once (a new install
/// answers on the onboarding's Intro instead), see
/// [SettingsStore.languagePromptVersion].
const kLanguagePromptVersion = 1;

@JsonSerializable()
class SettingsStore extends _SettingsStoreBase with _$SettingsStore {
  SettingsStore();

  factory SettingsStore.fromJson(Map<String, dynamic> json) =>
      _$SettingsStoreFromJson(json)
        .._applyChatSyncDefault()
        .._applyTelemetryConsentVersion();
  Map<String, dynamic> toJson() => _$SettingsStoreToJson(this);
}

abstract class _SettingsStoreBase with Store {
  // * General Settings
  // Theme defaults
  static const defaultThemeType = ThemeType.system;

  /// Electric lime, ONSET's own accent rather than Twitch's purple
  /// (`0xff9146ff`). Users who already picked a colour
  /// keep it — this only applies to fresh installs and to a settings reset.
  static const defaultAccentColor = 0xffc8ff3d;

  // Stream card defaults
  static const defaultShowThumbnails = true;
  static const defaultLargeStreamCard = false;

  // UI visibility defaults
  static const defaultShowFollowedCategories = true;
  static const defaultShowFollowedVideos = true;
  static const defaultShowOfflineChannels = true;
  static const defaultShowStreamFilterChips = true;

  // Browse defaults ('' is every language)
  static const defaultStreamLanguage = '';
  static const defaultHiddenContentLabels = <String>[];
  static const defaultChatBubbleEvents = <String>[];
  static const defaultNoticesHiddenChannelIds = <String>[];
  static const defaultHiddenChannelIds = <String>[];
  static const defaultStartTab = HomeTab.following;
  static const defaultFollowedSort = FollowedSort.viewers;

  // Links defaults
  static const defaultLaunchUrlExternal = false;
  static const defaultConfirmExternalLinks = true;

  // Notifications defaults
  static const defaultMentionNotifications = true;

  // Theme options
  @JsonKey(defaultValue: defaultThemeType, unknownEnumValue: ThemeType.system)
  @observable
  var themeType = defaultThemeType;

  @JsonKey(defaultValue: defaultAccentColor)
  @observable
  var accentColor = defaultAccentColor;

  // Stream card options
  @JsonKey(defaultValue: defaultShowThumbnails)
  @observable
  var showThumbnails = defaultShowThumbnails;

  @JsonKey(defaultValue: defaultLargeStreamCard)
  @observable
  var largeStreamCard = defaultLargeStreamCard;

  // UI visibility options
  @JsonKey(defaultValue: defaultShowFollowedCategories)
  @observable
  var showFollowedCategories = defaultShowFollowedCategories;

  @JsonKey(defaultValue: defaultShowFollowedVideos)
  @observable
  var showFollowedVideos = defaultShowFollowedVideos;

  @JsonKey(defaultValue: defaultShowOfflineChannels)
  @observable
  var showOfflineChannels = defaultShowOfflineChannels;

  @JsonKey(defaultValue: defaultShowStreamFilterChips)
  @observable
  var showStreamFilterChips = defaultShowStreamFilterChips;

  /// The tab the app opens on (Following falls back to Live when logged
  /// out). Values saved before the navigation shell ('top', 'search') are
  /// read as their new places ([HomeTab.readStored]).
  @JsonKey(
    defaultValue: defaultStartTab,
    unknownEnumValue: HomeTab.following,
    readValue: HomeTab.readStored,
  )
  @observable
  var startTab = defaultStartTab;

  /// The order of the live channels in Following, remembered like Twitch's
  /// "Sorted by".
  @JsonKey(
    defaultValue: defaultFollowedSort,
    unknownEnumValue: FollowedSort.viewers,
  )
  @observable
  var followedSort = defaultFollowedSort;

  /// The language Top and category lists show (Helix `language`).
  @JsonKey(defaultValue: defaultStreamLanguage)
  @observable
  var streamLanguage = defaultStreamLanguage;

  /// Content classification labels (ids) whose streams are left out of
  /// browsing; followed channels always show.
  @JsonKey(defaultValue: defaultHiddenContentLabels)
  @observable
  List<String> hiddenContentLabels = defaultHiddenContentLabels;

  // Links options
  @JsonKey(defaultValue: defaultConfirmExternalLinks)
  @observable
  var confirmExternalLinks = defaultConfirmExternalLinks;

  @JsonKey(defaultValue: defaultLaunchUrlExternal)
  @observable
  var launchUrlExternal = defaultLaunchUrlExternal;

  // Notifications options

  /// A notice when someone mentions the viewer in a chat they are
  /// connected to while the app is in the background or in PiP.
  @JsonKey(defaultValue: defaultMentionNotifications)
  @observable
  var mentionNotifications = defaultMentionNotifications;

  @JsonKey(defaultValue: <String>[])
  @observable
  List<String> mutedWhisperUserIds = const [];

  @JsonKey(defaultValue: <String>[])
  @observable
  List<String> archivedWhisperUserIds = const [];

  @JsonKey(defaultValue: ClipDiscovery.all, unknownEnumValue: ClipDiscovery.all)
  @observable
  var clipDiscovery = ClipDiscovery.all;

  @JsonKey(defaultValue: false)
  @observable
  var dataSaver = false;

  @JsonKey(defaultValue: '')
  @observable
  var followedVideosSeenAt = '';

  @JsonKey(defaultValue: false)
  @observable
  var pointsIntroSeen = false;

  @JsonKey(defaultValue: 0)
  @observable
  var appOpens = 0;

  @JsonKey(defaultValue: 0)
  @observable
  var feedbackPromptAtOpen = 0;

  @JsonKey(defaultValue: false)
  @observable
  var feedbackPromptDone = false;

  @JsonKey(defaultValue: <String>[])
  @observable
  List<String> seenNewFeatures = const [];

  bool isNewFeature(String id) => !seenNewFeatures.contains(id);

  @action
  void markFeatureSeen(String id) {
    if (seenNewFeatures.contains(id)) return;
    seenNewFeatures = [...seenNewFeatures, id];
  }

  @JsonKey(defaultValue: false)
  @observable
  var hideViewerCount = false;

  @JsonKey(defaultValue: true)
  @observable
  var streamPreviews = true;

  @JsonKey(defaultValue: true)
  @observable
  var mutePreviews = true;

  @JsonKey(defaultValue: true)
  @observable
  var alertsOverLandscapeVideo = true;

  bool celebrationsSubtle({required bool landscape}) =>
      celebrationsOnVideo == CelebrationsOnVideo.subtle ||
      (landscape && !alertsOverLandscapeVideo);

  @JsonKey(defaultValue: <String, String>{})
  @observable
  Map<String, String> notInterestedChannels = const {};

  @action
  void markNotInterested(String userId, String name) =>
      notInterestedChannels = {...notInterestedChannels, userId: name};

  @action
  void clearNotInterested(String userId) => notInterestedChannels = {
    for (final entry in notInterestedChannels.entries)
      if (entry.key != userId) entry.key: entry.value,
  };

  /// The language of the app: the device's ([AppLanguage.system]) or one
  /// the viewer picked. Never reset with the other settings (a reset must
  /// not change the language the viewer reads them in).
  @JsonKey(
    defaultValue: AppLanguage.system,
    unknownEnumValue: AppLanguage.system,
  )
  @observable
  var appLanguage = AppLanguage.system;

  /// The language question version [appLanguage] was answered under (see
  /// [kLanguagePromptVersion]). Settings saved without it read 0: Home asks
  /// once. A new install starts at the current one and answers on the
  /// onboarding's Intro. Never reset, like [appLanguage].
  @JsonKey(defaultValue: 0)
  @observable
  var languagePromptVersion = kLanguagePromptVersion;

  /// The viewer chose [language] (the onboarding, the one-time question):
  /// the question is answered for good.
  @action
  void chooseLanguage(AppLanguage language) {
    appLanguage = language;
    languagePromptVersion = kLanguagePromptVersion;
  }

  // The language (appLanguage, languagePromptVersion) is kept out of this
  // reset on purpose: see [appLanguage].
  @action
  void resetGeneralSettings() {
    themeType = defaultThemeType;
    accentColor = defaultAccentColor;

    largeStreamCard = defaultLargeStreamCard;
    showThumbnails = defaultShowThumbnails;
    showFollowedCategories = defaultShowFollowedCategories;
    showFollowedVideos = defaultShowFollowedVideos;
    showOfflineChannels = defaultShowOfflineChannels;
    showStreamFilterChips = defaultShowStreamFilterChips;

    streamLanguage = defaultStreamLanguage;
    hiddenContentLabels = defaultHiddenContentLabels;
    startTab = defaultStartTab;
    followedSort = defaultFollowedSort;

    launchUrlExternal = defaultLaunchUrlExternal;

    mentionNotifications = defaultMentionNotifications;

    clipDiscovery = ClipDiscovery.all;
    hideViewerCount = false;
  }

  // * Video Settings
  // Player defaults
  static const defaultShowVideo = true;
  static const defaultPortraitVideoScale = 1.0;
  static const defaultPortraitChatHeight = PortraitChatHeight.low;
  static const defaultShowCaptions = false;
  static const defaultCaptionSize = CaptionSize.medium;
  static const defaultCaptionBackground = CaptionBackground.black;
  static const defaultCaptionLanguage = '';
  static const defaultWarnMatureContent = true;
  static const defaultDefaultToHighestQuality = false;
  static const defaultUseTextureRendering = true;
  static const defaultKeepScreenAwake = true;
  static const defaultBackgroundAudio = false;
  static const defaultBackgroundAudioHeadphonesOnly = false;
  static const defaultAutoPictureInPicture = true;
  static const defaultPlayerEngine = PlayerEngine.ivs;
  static const defaultLiveCatchUpMode = LiveCatchUpMode.speedUp;

  /// Ultra for an install that never saved a profile: every launch saves the
  /// whole store, so an install that ran before keeps the profile it has,
  /// picked or not (the two cannot be told apart).
  static const defaultBufferProfile = BufferProfile.ultra;
  static const defaultAutoLatency = true;
  static const defaultVodAutoplay = VodAutoplay.always;

  // Overlay defaults
  static const defaultShowOverlay = true;
  static const defaultToggleableOverlay = false;
  static const defaultShowLatency = true;
  static const defaultShowClipButton = true;
  static const defaultShowVideosButton = true;
  static const defaultShowShareButton = true;
  static const defaultShowPipButton = true;
  static const defaultShowRefreshButton = true;
  static const defaultShowLiveStats = true;
  static const defaultFullscreenSwipeGestures = true;

  // Player options
  @JsonKey(name: 'showVideo', defaultValue: defaultShowVideo)
  @observable
  var savedShowVideo = defaultShowVideo;

  @JsonKey(includeFromJson: false, includeToJson: false)
  @observable
  var chatOnlyForPage = false;

  @JsonKey(includeFromJson: false, includeToJson: false)
  bool get showVideo => savedShowVideo && !chatOnlyForPage;

  set showVideo(bool value) {
    runInAction(() {
      chatOnlyForPage = false;
      savedShowVideo = value;
    });
  }

  /// Warn before entering a channel with content classification labels.
  @JsonKey(defaultValue: defaultWarnMatureContent)
  @observable
  var warnMatureContent = defaultWarnMatureContent;

  /// Closed captions over the video, when a stream has them (IVS only).
  @JsonKey(defaultValue: defaultShowCaptions)
  @observable
  var showCaptions = defaultShowCaptions;

  /// The caption line's size (Twitch's is Medium).
  @JsonKey(
    defaultValue: defaultCaptionSize,
    unknownEnumValue: CaptionSize.medium,
  )
  @observable
  var captionSize = defaultCaptionSize;

  /// What sits behind the caption line (Twitch's is Black).
  @JsonKey(
    defaultValue: defaultCaptionBackground,
    unknownEnumValue: CaptionBackground.black,
  )
  @observable
  var captionBackground = defaultCaptionBackground;

  /// The language of the caption track last picked, chosen again when a
  /// stream offers it ('' for the player's first track).
  @JsonKey(defaultValue: defaultCaptionLanguage)
  @observable
  var captionLanguage = defaultCaptionLanguage;

  /// The portrait video's width share (smaller leaves more room to chat).
  @JsonKey(defaultValue: defaultPortraitVideoScale)
  @observable
  var portraitVideoScale = defaultPortraitVideoScale;

  @JsonKey(
    defaultValue: defaultPortraitChatHeight,
    unknownEnumValue: defaultPortraitChatHeight,
    readValue: readPortraitChatHeight,
  )
  @observable
  var portraitChatHeight = defaultPortraitChatHeight;

  @JsonKey(defaultValue: defaultDefaultToHighestQuality)
  @observable
  var defaultToHighestQuality = defaultDefaultToHighestQuality;

  @JsonKey(defaultValue: defaultUseTextureRendering)
  @observable
  var useTextureRendering = defaultUseTextureRendering;

  @JsonKey(defaultValue: defaultKeepScreenAwake)
  @observable
  var keepScreenAwake = defaultKeepScreenAwake;

  /// Keeps a live stream's sound playing outside the app, with a media
  /// notification (Android).
  @JsonKey(defaultValue: defaultBackgroundAudio)
  @observable
  var backgroundAudio = defaultBackgroundAudio;

  @JsonKey(defaultValue: defaultBackgroundAudioHeadphonesOnly)
  @observable
  var backgroundAudioHeadphonesOnly = defaultBackgroundAudioHeadphonesOnly;

  @JsonKey(defaultValue: defaultAutoPictureInPicture)
  @observable
  var autoPictureInPicture = defaultAutoPictureInPicture;

  @JsonKey(
    defaultValue: defaultPlayerEngine,
    unknownEnumValue: PlayerEngine.ivs,
  )
  @observable
  var playerEngine = defaultPlayerEngine;

  /// How the IVS player gets back to the live edge after falling behind.
  @JsonKey(
    defaultValue: defaultLiveCatchUpMode,
    unknownEnumValue: LiveCatchUpMode.speedUp,
  )
  @observable
  var liveCatchUpMode = defaultLiveCatchUpMode;

  /// IVS low-latency buffer targets. An unknown saved value reads as
  /// Standard, the profile that rebuffers least.
  @JsonKey(
    defaultValue: defaultBufferProfile,
    unknownEnumValue: BufferProfile.standard,
  )
  @observable
  var bufferProfile = defaultBufferProfile;

  /// Keeps a live IVS stream close to live by playing it very slightly
  /// faster when it drifts behind, without ever reloading it; with Ultra,
  /// repeated stalls make the next streams use Standard for a while.
  @JsonKey(defaultValue: defaultAutoLatency)
  @observable
  var autoLatency = defaultAutoLatency;

  /// When the next video starts by itself at the end of a VOD (Twitch's
  /// "Video Autoplaying").
  @JsonKey(
    defaultValue: defaultVodAutoplay,
    unknownEnumValue: VodAutoplay.always,
  )
  @observable
  var vodAutoplay = defaultVodAutoplay;

  // Overlay options
  @JsonKey(defaultValue: defaultShowOverlay)
  @observable
  var showOverlay = defaultShowOverlay;

  @JsonKey(defaultValue: defaultToggleableOverlay)
  @observable
  var toggleableOverlay = defaultToggleableOverlay;

  @JsonKey(defaultValue: defaultShowLatency)
  @observable
  var showLatency = defaultShowLatency;

  @JsonKey(defaultValue: defaultShowClipButton)
  @observable
  var showClipButton = defaultShowClipButton;

  @JsonKey(defaultValue: defaultShowVideosButton)
  @observable
  var showVideosButton = defaultShowVideosButton;

  @JsonKey(defaultValue: defaultShowShareButton)
  @observable
  var showShareButton = defaultShowShareButton;

  @JsonKey(defaultValue: defaultShowPipButton)
  @observable
  var showPipButton = defaultShowPipButton;

  @JsonKey(defaultValue: defaultShowRefreshButton)
  @observable
  var showRefreshButton = defaultShowRefreshButton;

  @JsonKey(defaultValue: defaultShowLiveStats)
  @observable
  var showLiveStats = defaultShowLiveStats;

  @JsonKey(defaultValue: defaultFullscreenSwipeGestures)
  @observable
  var fullscreenSwipeGestures = defaultFullscreenSwipeGestures;

  @action
  void resetVideoSettings() {
    showVideo = defaultShowVideo;
    portraitVideoScale = defaultPortraitVideoScale;
    portraitChatHeight = defaultPortraitChatHeight;
    showCaptions = defaultShowCaptions;
    captionSize = defaultCaptionSize;
    captionBackground = defaultCaptionBackground;
    captionLanguage = defaultCaptionLanguage;
    warnMatureContent = defaultWarnMatureContent;
    defaultToHighestQuality = defaultDefaultToHighestQuality;
    useTextureRendering = defaultUseTextureRendering;
    keepScreenAwake = defaultKeepScreenAwake;
    backgroundAudio = defaultBackgroundAudio;
    backgroundAudioHeadphonesOnly = defaultBackgroundAudioHeadphonesOnly;
    autoPictureInPicture = defaultAutoPictureInPicture;
    playerEngine = defaultPlayerEngine;
    liveCatchUpMode = defaultLiveCatchUpMode;
    bufferProfile = defaultBufferProfile;
    autoLatency = defaultAutoLatency;
    vodAutoplay = defaultVodAutoplay;

    showOverlay = defaultShowOverlay;
    toggleableOverlay = defaultToggleableOverlay;
    showLatency = defaultShowLatency;
    showClipButton = defaultShowClipButton;
    showVideosButton = defaultShowVideosButton;
    showShareButton = defaultShowShareButton;
    showPipButton = defaultShowPipButton;
    showRefreshButton = defaultShowRefreshButton;
    showLiveStats = defaultShowLiveStats;
    fullscreenSwipeGestures = defaultFullscreenSwipeGestures;

    dataSaver = false;
    streamPreviews = true;
    mutePreviews = true;
    alertsOverLandscapeVideo = true;
  }

  // * Chat Settings
  // Message sizing defaults
  static const defaultBadgeScale = 1.0;
  static const defaultEmoteScale = 1.0;
  static const defaultMessageScale = 1.0;
  static const defaultMessageSpacing = 8.0;
  static const defaultFontSize = 12.0;

  // Message appearance defaults
  static const defaultShowDeletedMessages = true;
  static const defaultShowModerationNotices = true;
  static const defaultAnimateEmotes = true;
  static const defaultShowGifs = true;
  static const defaultAnimateGifs = true;
  static const defaultShowLinkPreviews = true;
  static const defaultShowChatMessageDividers = false;
  static const defaultTimestampType = TimestampType.disabled;
  static const defaultShowUserCardTimes = true;
  static const defaultReadableNameColors = true;
  static const defaultIncreaseChatContrast = false;

  // Delay defaults
  /// Chat waits as long as the video is behind live, so answers to the
  /// streamer never show before the question (see [chatSyncDefaultApplied]).
  static const defaultAutoSyncChatDelay = true;
  static const defaultChatDelay = 0.0;
  static const defaultChatDelayMargin = 0.5;

  // Alert defaults
  static const defaultHighlightFirstTimeChatter = true;
  static const defaultShowUserNotices = true;
  static const defaultHideChatSystemMessages = false;
  // On for new installs: a bomb of five or more is
  // one row with its recipients inside. Every launch saves the whole store,
  // so an install that already ran keeps the value it saved.
  static const defaultCollapseGiftBombs = true;
  static const defaultHideGiftSubNotices = false;
  static const defaultHideGiftCount = false;
  static const defaultShowHypeTrain = true;
  static const defaultShowCommunityHighlights = true;
  static const defaultShowCelebrations = true;
  static const defaultCelebrationsOnVideo = CelebrationsOnVideo.full;

  // Layout defaults
  static const defaultEmoteMenuButtonOnLeft = false;

  // Landscape mode defaults
  static const defaultLandscapeChatLeftSide = false;
  static const defaultLandscapeForceVerticalChat = false;
  static const defaultLandscapeCutout = LandscapeCutoutType.none;
  static const defaultChatWidth = 0.2;
  static const defaultOverlayChatTop = 0.0;
  static const defaultOverlayChatHeight = 1.0;
  static const defaultFullScreenChatOverlayOpacity = 0.5;
  static const defaultTapToCloseOverlayChat = false;
  static const defaultHidePinnedInFullscreen = true;
  static const defaultShowModActionsInChat = true;
  static const defaultSwipeToModerate = true;
  static const defaultSwipeTimeoutSeconds = 600;
  static const defaultLandscapeChatModes = [
    LandscapeChatMode.overlay,
    LandscapeChatMode.column,
    LandscapeChatMode.hidden,
  ];

  // mute words defaults
  static const defaultMutedWords = <String>[];
  static const defaultMatchWholeWord = true;

  // Twitch's chat filters: off until turned on, every category then on.
  static const defaultChatFiltersEnabled = false;
  static const defaultChatFilterDiscrimination = true;
  static const defaultChatFilterSexual = true;
  static const defaultChatFilterHarassment = true;
  static const defaultChatFilterProfanity = true;

  // Autocomplete defaults
  static const defaultAutocomplete = true;

  // Emotes and badges defaults
  static const defaultShowTwitchEmotes = true;
  static const defaultShowTwitchBadges = true;
  static const defaultShow7TVEmotes = true;
  static const defaultShowBTTVEmotes = true;
  static const defaultShowBTTVBadges = true;
  static const defaultShowFFZEmotes = true;
  static const defaultShowFFZBadges = true;
  static const defaultShow7TVBadges = true;
  static const defaultShow7TVPaints = true;
  static const defaultShow7TVPersonalEmotes = true;
  static const defaultShowBTTVPersonalEmotes = true;
  static const defaultShowFFZRoomBadges = true;
  static const defaultShowEmoteChangeNotices = true;

  // Recent messages defaults
  static const defaultShowRecentMessages = false;

  // Chat tabs defaults
  static const defaultPersistChatTabs = true;
  static const defaultSecondaryTabs = <PersistedChatTab>[];

  // Message sizing options
  @JsonKey(defaultValue: defaultBadgeScale)
  @observable
  var badgeScale = defaultBadgeScale;

  @JsonKey(defaultValue: defaultEmoteScale)
  @observable
  var emoteScale = defaultEmoteScale;

  @JsonKey(defaultValue: defaultMessageScale)
  @observable
  var messageScale = defaultMessageScale;

  @JsonKey(defaultValue: defaultMessageSpacing)
  @observable
  var messageSpacing = defaultMessageSpacing;

  @JsonKey(defaultValue: defaultFontSize)
  @observable
  var fontSize = defaultFontSize;

  // Message appearance options
  /// Saved under a new key since the default became true: older installs hold
  /// `showDeletedMessages: false`, mostly the old default nobody chose. The old
  /// key is ignored, so every install shows deleted messages without a tap
  /// once, including one whose owner had turned them off on purpose: they have
  /// to turn the switch off again. Choices saved after that are kept.
  @JsonKey(
    name: 'revealDeletedMessages',
    defaultValue: defaultShowDeletedMessages,
  )
  @observable
  var showDeletedMessages = defaultShowDeletedMessages;

  /// Animated emotes move in chat; off shows their first frame.
  @JsonKey(defaultValue: defaultAnimateEmotes)
  @observable
  var animateEmotes = defaultAnimateEmotes;

  /// GIFs sent with Twitch's GIF keyboard are drawn in chat; off shows their
  /// title instead (Twitch's "Show GIFs in chat").
  @JsonKey(defaultValue: defaultShowGifs)
  @observable
  var showGifs = defaultShowGifs;

  /// Chat GIFs play; off shows their first frame (Twitch's "Animated GIFs").
  @JsonKey(defaultValue: defaultAnimateGifs)
  @observable
  var animateGifs = defaultAnimateGifs;

  /// A card under chat messages that link a clip or a video.
  @JsonKey(defaultValue: defaultShowLinkPreviews)
  @observable
  var showLinkPreviews = defaultShowLinkPreviews;

  /// A line in chat when someone is timed out or banned.
  @JsonKey(defaultValue: defaultShowModerationNotices)
  @observable
  var showModerationNotices = defaultShowModerationNotices;

  @JsonKey(defaultValue: defaultShowChatMessageDividers)
  @observable
  var showChatMessageDividers = defaultShowChatMessageDividers;

  @JsonKey(
    defaultValue: defaultTimestampType,
    unknownEnumValue: TimestampType.disabled,
  )
  @observable
  var timestampType = defaultTimestampType;

  @JsonKey(defaultValue: defaultShowUserCardTimes)
  @observable
  var showUserCardTimes = defaultShowUserCardTimes;

  @JsonKey(defaultValue: defaultReadableNameColors)
  @observable
  var readableNameColors = defaultReadableNameColors;

  @JsonKey(defaultValue: defaultIncreaseChatContrast)
  @observable
  var increaseChatContrast = defaultIncreaseChatContrast;

  @computed
  double? get nameColorContrast => increaseChatContrast
      ? highNameColorContrast
      : readableNameColors
      ? readableNameColorContrast
      : null;

  // Delay options
  @JsonKey(defaultValue: defaultAutoSyncChatDelay)
  @observable
  var autoSyncChatDelay = defaultAutoSyncChatDelay;

  @JsonKey(defaultValue: defaultChatDelay)
  @observable
  var chatDelay = defaultChatDelay;

  @JsonKey(defaultValue: defaultChatDelayMargin)
  @observable
  var chatDelayMargin = defaultChatDelayMargin;

  @JsonKey(includeFromJson: false, includeToJson: false)
  @observable
  var syncedChatDelay = defaultChatDelay;

  /// Whether the switch of [autoSyncChatDelay] to on by default reached
  /// these settings. Saved settings always store the old `false` default,
  /// so it is turned on once for settings that never chose a delay (a
  /// manual delay is kept); turning it off afterwards sticks.
  @JsonKey(defaultValue: false)
  var chatSyncDefaultApplied = false;

  void _applyChatSyncDefault() {
    if (chatSyncDefaultApplied) return;
    chatSyncDefaultApplied = true;
    if (chatDelay == 0) autoSyncChatDelay = true;
  }

  @computed
  double get effectiveChatDelay => autoSyncChatDelay
      ? (syncedChatDelay > 0 ? syncedChatDelay + chatDelayMargin : 0.0)
      : chatDelay;

  // Alert options
  @JsonKey(defaultValue: defaultHighlightFirstTimeChatter)
  @observable
  var highlightFirstTimeChatter = defaultHighlightFirstTimeChatter;

  @JsonKey(defaultValue: defaultShowUserNotices)
  @observable
  var showUserNotices = defaultShowUserNotices;

  @JsonKey(defaultValue: defaultHideChatSystemMessages)
  @observable
  var hideChatSystemMessages = defaultHideChatSystemMessages;

  /// Whether a gift bomb shows only its header. Off by default: Twitch shows
  /// the header and then one line per gifted sub.
  @JsonKey(defaultValue: defaultCollapseGiftBombs)
  @observable
  var collapseGiftBombs = defaultCollapseGiftBombs;

  @JsonKey(defaultValue: defaultHideGiftSubNotices)
  @observable
  var hideGiftSubNotices = defaultHideGiftSubNotices;

  @JsonKey(defaultValue: defaultHideGiftCount)
  @observable
  var hideGiftCount = defaultHideGiftCount;

  @JsonKey(defaultValue: defaultChatBubbleEvents)
  @observable
  List<String> chatBubbleEvents = defaultChatBubbleEvents;

  @JsonKey(defaultValue: defaultNoticesHiddenChannelIds)
  @observable
  List<String> noticesHiddenChannelIds = defaultNoticesHiddenChannelIds;

  @JsonKey(defaultValue: defaultHiddenChannelIds)
  @observable
  List<String> hiddenChannelIds = defaultHiddenChannelIds;

  bool showsNoticesIn(String channelId) =>
      showUserNotices && !noticesHiddenChannelIds.contains(channelId);

  @JsonKey(defaultValue: defaultShowHypeTrain)
  @observable
  var showHypeTrain = defaultShowHypeTrain;

  @JsonKey(defaultValue: defaultShowCommunityHighlights)
  @observable
  var showCommunityHighlights = defaultShowCommunityHighlights;

  /// Whether Twitch's celebration animations play over the channel.
  ///
  /// Twitch offers the same switch; a full-screen animation on every gifted
  /// sub is not to everyone's taste, and on a busy channel it is frequent.
  @JsonKey(defaultValue: defaultShowCelebrations)
  @observable
  var showCelebrations = defaultShowCelebrations;

  /// How a celebration shows while [showCelebrations] is on: over the video
  /// (today's behaviour), or as a compact line in chat. An unknown stored
  /// value reads as the default.
  @JsonKey(
    defaultValue: defaultCelebrationsOnVideo,
    unknownEnumValue: CelebrationsOnVideo.full,
  )
  @observable
  var celebrationsOnVideo = defaultCelebrationsOnVideo;

  // Layout options
  @JsonKey(defaultValue: defaultEmoteMenuButtonOnLeft)
  @observable
  var emoteMenuButtonOnLeft = defaultEmoteMenuButtonOnLeft;

  // Landscape mode options
  @JsonKey(defaultValue: defaultLandscapeChatLeftSide)
  @observable
  var landscapeChatLeftSide = defaultLandscapeChatLeftSide;

  @JsonKey(defaultValue: defaultLandscapeForceVerticalChat)
  @observable
  var landscapeForceVerticalChat = defaultLandscapeForceVerticalChat;

  @JsonKey(defaultValue: defaultLandscapeCutout)
  @observable
  var landscapeCutout = defaultLandscapeCutout;

  @JsonKey(defaultValue: defaultChatWidth)
  @observable
  var chatWidth = defaultChatWidth;

  @JsonKey(defaultValue: defaultOverlayChatTop)
  @observable
  var overlayChatTop = defaultOverlayChatTop;

  @JsonKey(defaultValue: defaultOverlayChatHeight)
  @observable
  var overlayChatHeight = defaultOverlayChatHeight;

  @JsonKey(defaultValue: defaultFullScreenChatOverlayOpacity)
  @observable
  var fullScreenChatOverlayOpacity = defaultFullScreenChatOverlayOpacity;

  @JsonKey(defaultValue: defaultTapToCloseOverlayChat)
  @observable
  var tapToCloseOverlayChat = defaultTapToCloseOverlayChat;

  @JsonKey(defaultValue: defaultHidePinnedInFullscreen)
  @observable
  var hidePinnedInFullscreen = defaultHidePinnedInFullscreen;

  @JsonKey(defaultValue: defaultShowModActionsInChat)
  @observable
  var showModActionsInChat = defaultShowModActionsInChat;

  @JsonKey(defaultValue: defaultSwipeToModerate)
  @observable
  var swipeToModerate = defaultSwipeToModerate;

  @JsonKey(defaultValue: defaultSwipeTimeoutSeconds)
  @observable
  var swipeTimeoutSeconds = defaultSwipeTimeoutSeconds;

  @JsonKey(defaultValue: false)
  @observable
  var swipeIntroSeen = false;

  @JsonKey(fromJson: landscapeChatModesFromJson)
  @observable
  List<LandscapeChatMode> landscapeChatModes = defaultLandscapeChatModes;

  @computed
  List<LandscapeChatMode> get switchableLandscapeChatModes {
    final chosen = LandscapeChatMode.values
        .where(landscapeChatModes.contains)
        .toList();
    return chosen.length < minLandscapeChatModes
        ? defaultLandscapeChatModes
        : chosen;
  }

  @action
  void setLandscapeChatMode(LandscapeChatMode mode, {required bool on}) {
    final next = {...switchableLandscapeChatModes};
    if (on) {
      next.add(mode);
    } else {
      next.remove(mode);
    }
    if (next.length < minLandscapeChatModes) return;
    landscapeChatModes = LandscapeChatMode.values.where(next.contains).toList();
    final current = landscapeChatMode;
    if (!on && current == mode) {
      showLandscapeChatMode(nextLandscapeChatMode(current, landscapeChatModes));
    }
  }

  LandscapeChatMode get landscapeChatMode => !fullScreen
      ? LandscapeChatMode.column
      : fullScreenChatOverlay
      ? LandscapeChatMode.overlay
      : LandscapeChatMode.hidden;

  @action
  void showLandscapeChatMode(LandscapeChatMode mode) {
    fullScreen = mode != LandscapeChatMode.column;
    if (mode != LandscapeChatMode.column) {
      fullScreenChatOverlay = mode == LandscapeChatMode.overlay;
    }
  }

  // Autocomplete options
  @JsonKey(defaultValue: defaultAutocomplete)
  @observable
  var autocomplete = defaultAutocomplete;

  // Emotes and badges
  @JsonKey(defaultValue: defaultShowTwitchEmotes)
  @observable
  var showTwitchEmotes = defaultShowTwitchEmotes;

  @JsonKey(defaultValue: defaultShowTwitchBadges)
  @observable
  var showTwitchBadges = defaultShowTwitchBadges;

  @JsonKey(defaultValue: defaultShow7TVEmotes)
  @observable
  var show7TVEmotes = defaultShow7TVEmotes;

  @JsonKey(defaultValue: defaultShowBTTVEmotes)
  @observable
  var showBTTVEmotes = defaultShowBTTVEmotes;

  @JsonKey(defaultValue: defaultShowBTTVBadges)
  @observable
  var showBTTVBadges = defaultShowBTTVBadges;

  @JsonKey(defaultValue: defaultShowFFZEmotes)
  @observable
  var showFFZEmotes = defaultShowFFZEmotes;

  @JsonKey(defaultValue: defaultShowFFZBadges)
  @observable
  var showFFZBadges = defaultShowFFZBadges;

  @JsonKey(defaultValue: defaultShow7TVBadges)
  @observable
  var show7TVBadges = defaultShow7TVBadges;

  @JsonKey(defaultValue: defaultShow7TVPaints)
  @observable
  var show7TVPaints = defaultShow7TVPaints;

  @JsonKey(defaultValue: defaultShow7TVPersonalEmotes)
  @observable
  var show7TVPersonalEmotes = defaultShow7TVPersonalEmotes;

  @JsonKey(defaultValue: defaultShowBTTVPersonalEmotes)
  @observable
  var showBTTVPersonalEmotes = defaultShowBTTVPersonalEmotes;

  @JsonKey(defaultValue: defaultShowFFZRoomBadges)
  @observable
  var showFFZRoomBadges = defaultShowFFZRoomBadges;

  @JsonKey(defaultValue: defaultShowEmoteChangeNotices)
  @observable
  var showEmoteChangeNotices = defaultShowEmoteChangeNotices;

  // Recent messages
  @JsonKey(defaultValue: defaultShowRecentMessages)
  @observable
  var showRecentMessages = defaultShowRecentMessages;

  // Chat tabs
  @JsonKey(defaultValue: defaultPersistChatTabs)
  @observable
  var persistChatTabs = defaultPersistChatTabs;

  @JsonKey(defaultValue: defaultSecondaryTabs)
  @observable
  var secondaryTabs = defaultSecondaryTabs;

  @JsonKey(defaultValue: defaultMutedWords)
  @observable
  List<String> mutedWords = defaultMutedWords;

  @JsonKey(defaultValue: defaultMatchWholeWord)
  @observable
  bool matchWholeWord = defaultMatchWholeWord;

  /// Hides the words AutoMod rates 3 or more in a category turned on below,
  /// like Twitch's "Enable filtering in chat".
  @JsonKey(defaultValue: defaultChatFiltersEnabled)
  @observable
  bool chatFiltersEnabled = defaultChatFiltersEnabled;

  @JsonKey(defaultValue: defaultChatFilterDiscrimination)
  @observable
  bool chatFilterDiscrimination = defaultChatFilterDiscrimination;

  @JsonKey(defaultValue: defaultChatFilterSexual)
  @observable
  bool chatFilterSexual = defaultChatFilterSexual;

  @JsonKey(defaultValue: defaultChatFilterHarassment)
  @observable
  bool chatFilterHarassment = defaultChatFilterHarassment;

  @JsonKey(defaultValue: defaultChatFilterProfanity)
  @observable
  bool chatFilterProfanity = defaultChatFilterProfanity;

  @action
  void resetChatSettings() {
    badgeScale = defaultBadgeScale;
    emoteScale = defaultEmoteScale;
    messageScale = defaultMessageScale;
    messageSpacing = defaultMessageSpacing;
    fontSize = defaultFontSize;

    showDeletedMessages = defaultShowDeletedMessages;
    showModerationNotices = defaultShowModerationNotices;
    animateEmotes = defaultAnimateEmotes;
    showGifs = defaultShowGifs;
    animateGifs = defaultAnimateGifs;
    showLinkPreviews = defaultShowLinkPreviews;
    showChatMessageDividers = defaultShowChatMessageDividers;
    timestampType = defaultTimestampType;
    showUserCardTimes = defaultShowUserCardTimes;
    readableNameColors = defaultReadableNameColors;
    increaseChatContrast = defaultIncreaseChatContrast;

    autoSyncChatDelay = defaultAutoSyncChatDelay;
    chatDelay = defaultChatDelay;
    chatDelayMargin = defaultChatDelayMargin;
    syncedChatDelay = defaultChatDelay;

    highlightFirstTimeChatter = defaultHighlightFirstTimeChatter;
    showUserNotices = defaultShowUserNotices;
    hideChatSystemMessages = defaultHideChatSystemMessages;
    collapseGiftBombs = defaultCollapseGiftBombs;
    hideGiftSubNotices = defaultHideGiftSubNotices;
    hideGiftCount = defaultHideGiftCount;
    chatBubbleEvents = defaultChatBubbleEvents;
    noticesHiddenChannelIds = defaultNoticesHiddenChannelIds;
    showHypeTrain = defaultShowHypeTrain;
    showCommunityHighlights = defaultShowCommunityHighlights;
    showCelebrations = defaultShowCelebrations;
    celebrationsOnVideo = defaultCelebrationsOnVideo;

    emoteMenuButtonOnLeft = defaultEmoteMenuButtonOnLeft;

    landscapeChatLeftSide = defaultLandscapeChatLeftSide;
    landscapeForceVerticalChat = defaultLandscapeForceVerticalChat;
    landscapeCutout = defaultLandscapeCutout;
    chatWidth = defaultChatWidth;
    overlayChatTop = defaultOverlayChatTop;
    overlayChatHeight = defaultOverlayChatHeight;
    fullScreenChatOverlayOpacity = defaultFullScreenChatOverlayOpacity;
    tapToCloseOverlayChat = defaultTapToCloseOverlayChat;
    hidePinnedInFullscreen = defaultHidePinnedInFullscreen;
    showModActionsInChat = defaultShowModActionsInChat;
    swipeToModerate = defaultSwipeToModerate;
    swipeTimeoutSeconds = defaultSwipeTimeoutSeconds;
    swipeIntroSeen = false;
    landscapeChatModes = defaultLandscapeChatModes;

    mutedWords = defaultMutedWords;
    matchWholeWord = defaultMatchWholeWord;

    chatFiltersEnabled = defaultChatFiltersEnabled;
    chatFilterDiscrimination = defaultChatFilterDiscrimination;
    chatFilterSexual = defaultChatFilterSexual;
    chatFilterHarassment = defaultChatFilterHarassment;
    chatFilterProfanity = defaultChatFilterProfanity;

    autocomplete = defaultAutocomplete;

    showTwitchEmotes = defaultShowTwitchEmotes;
    showTwitchBadges = defaultShowTwitchBadges;
    show7TVEmotes = defaultShow7TVEmotes;
    showBTTVEmotes = defaultShowBTTVEmotes;
    showBTTVBadges = defaultShowBTTVBadges;
    showFFZEmotes = defaultShowFFZEmotes;
    showFFZBadges = defaultShowFFZBadges;
    show7TVBadges = defaultShow7TVBadges;
    show7TVPaints = defaultShow7TVPaints;
    show7TVPersonalEmotes = defaultShow7TVPersonalEmotes;
    showBTTVPersonalEmotes = defaultShowBTTVPersonalEmotes;
    showFFZRoomBadges = defaultShowFFZRoomBadges;
    showEmoteChangeNotices = defaultShowEmoteChangeNotices;

    showRecentMessages = defaultShowRecentMessages;

    persistChatTabs = defaultPersistChatTabs;
    secondaryTabs = defaultSecondaryTabs;
  }

  // * Other settings

  /// Off until the viewer opts in. Every launch saves the whole store, so an
  /// install that already ran keeps the value it saved: only installs that
  /// never saved one, and a settings reset, get this default.
  static const defaultShareCrashLogsAndAnalytics = false;

  @JsonKey(defaultValue: defaultShareCrashLogsAndAnalytics)
  @observable
  var shareCrashLogsAndAnalytics = defaultShareCrashLogsAndAnalytics;

  /// The consent version [shareCrashLogsAndAnalytics] was chosen under (see
  /// [kTelemetryConsentVersion]). Builds before it had the switch on by
  /// default, ticked in the onboarding, and every launch saved it: a saved
  /// "on" there is no consent. Settings saved without it read 0, are turned
  /// off once as they load (before anything reads the setting), and keep the
  /// viewer's choice from then on. A new install starts at the current one.
  /// Observable so that a change is written to disk at once.
  @JsonKey(defaultValue: 0)
  @observable
  var telemetryConsentVersion = kTelemetryConsentVersion;

  void _applyTelemetryConsentVersion() {
    if (telemetryConsentVersion >= kTelemetryConsentVersion) return;
    telemetryConsentVersion = kTelemetryConsentVersion;
    shareCrashLogsAndAnalytics = false;
  }

  @action
  void resetOtherSettings() {
    shareCrashLogsAndAnalytics = defaultShareCrashLogsAndAnalytics;
    telemetryConsentVersion = kTelemetryConsentVersion;
  }

  // * Global configs
  static const defaultFullScreen = false;
  static const defaultFullScreenChatOverlay = false;
  static const defaultPinnedChannelIds = <String>[];
  static const defaultHiddenPinnedChatIds = <String>[];

  @JsonKey(defaultValue: defaultFullScreen)
  @observable
  var fullScreen = defaultFullScreen;

  @JsonKey(defaultValue: defaultFullScreenChatOverlay)
  @observable
  var fullScreenChatOverlay = defaultFullScreenChatOverlay;

  @JsonKey(defaultValue: defaultPinnedChannelIds)
  @observable
  var pinnedChannelIds = defaultPinnedChannelIds;

  @JsonKey(defaultValue: false)
  @observable
  var animatedEmotesCalloutShown = false;

  static const maxHiddenPinnedChats = 50;

  @JsonKey(defaultValue: defaultHiddenPinnedChatIds)
  @observable
  var hiddenPinnedChatIds = defaultHiddenPinnedChatIds;

  @action
  void hidePinnedChat(String pinId) {
    if (hiddenPinnedChatIds.contains(pinId)) return;
    final kept = [...hiddenPinnedChatIds, pinId];
    hiddenPinnedChatIds = kept.length > maxHiddenPinnedChats
        ? kept.sublist(kept.length - maxHiddenPinnedChats)
        : kept;
  }

  @action
  void resetGlobalConfigs() {
    fullScreen = defaultFullScreen;
    fullScreenChatOverlay = defaultFullScreenChatOverlay;
    pinnedChannelIds = defaultPinnedChannelIds;
    hiddenChannelIds = defaultHiddenChannelIds;
    hiddenPinnedChatIds = defaultHiddenPinnedChatIds;
  }

  /// Every setting back to its default, except the language (see
  /// [appLanguage]).
  @action
  void resetAllSettings() {
    resetGeneralSettings();
    resetVideoSettings();
    resetChatSettings();
    resetOtherSettings();
    resetGlobalConfigs();
  }
}

/// The language of the app ([SettingsStore.appLanguage]).
enum AppLanguage {
  /// The device's: Japanese on a Japanese device, French on a French device,
  /// English otherwise (resolveAppLocale in lib/l10n/l10n.dart).
  system,
  en,
  fr,
  ja;

  /// The locale it forces, none for [system].
  Locale? get locale => switch (this) {
    system => null,
    en => const Locale('en'),
    fr => const Locale('fr'),
    ja => const Locale('ja'),
  };
}

enum ThemeType { system, light, dark }

/// Where the app opens ("Open the app on"): one of Home's top tabs, or
/// Browse.
enum HomeTab {
  following,
  live,
  clips,
  browse;

  /// The names saved before the navigation shell, and where they went: Top
  /// (top streams and categories) is Home's Live tab, Search lives in
  /// Browse.
  static final _legacyNames = Map<String, String>.unmodifiable({
    'top': live.name,
    'search': browse.name,
  });

  /// Reads the saved start tab of [json], moving a value saved before the
  /// navigation shell to its new place.
  static Object? readStored(Map<dynamic, dynamic> json, String key) {
    final value = json[key];
    return _legacyNames[value] ?? value;
  }
}

/// How Following orders its live channels. Twitch's other order,
/// "Recommended For You", is its own server ranking, which Helix does not
/// give.
enum FollowedSort { viewers, recent, name, category, recommended }

enum ClipDiscovery { all, featured }

enum TimestampType { disabled, twelve, twentyFour }

enum LandscapeCutoutType { none, left, right, both }

const readableNameColorContrast = 4.5;
const highNameColorContrast = 7.0;

enum LandscapeChatMode { overlay, column, hidden }

enum PortraitChatHeight {
  low,
  medium,
  high,
  custom;

  static const presets = [low, medium, high];
}

Object? readPortraitChatHeight(Map<dynamic, dynamic> json, String key) {
  final stored = json[key];
  if (stored != null) return stored;
  final scale = json['portraitVideoScale'];
  return scale is num && scale != 1.0 ? PortraitChatHeight.custom.name : null;
}

const minLandscapeChatModes = 2;

LandscapeChatMode nextLandscapeChatMode(
  LandscapeChatMode current,
  List<LandscapeChatMode> switchable,
) {
  const order = LandscapeChatMode.values;
  final start = order.indexOf(current);
  for (var step = 1; step <= order.length; step++) {
    final candidate = order[(start + step) % order.length];
    if (switchable.contains(candidate)) return candidate;
  }
  return current;
}

List<LandscapeChatMode> landscapeChatModesFromJson(List<dynamic>? names) =>
    names == null
    ? _SettingsStoreBase.defaultLandscapeChatModes
    : [
        for (final mode in LandscapeChatMode.values)
          if (names.contains(mode.name)) mode,
      ];

/// How the IVS player returns to the live edge after falling behind.
enum LiveCatchUpMode {
  /// Plays slightly faster until it is back at the live edge (official app).
  speedUp,

  /// Skips straight to the live edge after a rebuffer (previous behaviour).
  jumpToLive,
}

/// IVS low-latency buffer targets.
enum BufferProfile {
  /// IVS defaults, like the official app.
  standard,

  /// Smaller buffer for even lower latency; may rebuffer more.
  ultra,
}

/// When the next video plays by itself at the end of a VOD, with Twitch's
/// options and wording.
enum VodAutoplay {
  /// Twitch's default.
  always,
  wifiOnly,
  never,
}

/// How a celebration Twitch fires shows ("Celebrations on video").
enum CelebrationsOnVideo {
  /// The animation plays over the channel.
  full,

  /// Nothing covers the video: a compact line in chat says it instead.
  subtle,
}

/// Which engine plays the live video.
enum PlayerEngine {
  /// Amazon IVS player, built on the same video technology as Twitch, for
  /// low latency. Default.
  ivs,

  /// Native low-latency HLS player (media_kit / mpv). Fallback.
  nativeLowLatency,

  /// Original Twitch web embed in a WebView. Fallback.
  twitchWeb,
}
