module AWRadioFramework

import Codeware.*

public class AWRadioDashboardNativeRefreshCallback extends DelayCallback {
  private let m_service: wref<AWRadioDashboardService>;
  private let m_vehicle: wref<VehicleObject>;
  private let m_generation: Int32;

  public static func Create(service: ref<AWRadioDashboardService>, vehicle: wref<VehicleObject>, generation: Int32) -> ref<AWRadioDashboardNativeRefreshCallback> {
    let callback = new AWRadioDashboardNativeRefreshCallback();
    callback.m_service = service;
    callback.m_vehicle = vehicle;
    callback.m_generation = generation;
    return callback;
  }

  public func Call() -> Void {
    if IsDefined(this.m_service) {
      this.m_service.CompleteNativeRefresh(this.m_vehicle, this.m_generation);
    }
  }
}

public class AWRadioDashboardIntroductionCallback extends DelayCallback {
  private let m_service: wref<AWRadioDashboardService>;
  private let m_generation: Int32;

  public static func Create(service: ref<AWRadioDashboardService>, generation: Int32) -> ref<AWRadioDashboardIntroductionCallback> {
    let callback = new AWRadioDashboardIntroductionCallback();
    callback.m_service = service;
    callback.m_generation = generation;
    return callback;
  }

  public func Call() -> Void {
    if IsDefined(this.m_service) {
      this.m_service.CompleteStationIntroduction(this.m_generation);
    }
  }
}

public class AWRadioDashboardMarqueeCallback extends DelayCallback {
  private let m_controller: wref<RadioLogicController>;
  private let m_generation: Int32;

  public static func Create(controller: wref<RadioLogicController>, generation: Int32) -> ref<AWRadioDashboardMarqueeCallback> {
    let callback = new AWRadioDashboardMarqueeCallback();
    callback.m_controller = controller;
    callback.m_generation = generation;
    return callback;
  }

  public func Call() -> Void {
    if IsDefined(this.m_controller) {
      this.m_controller.AWRadioAdvanceDashboardMarquee(this.m_generation);
    }
  }
}

public class AWRadioDashboardService extends ScriptableService {
  private let m_controllers: array<wref<RadioLogicController>>;
  private let m_scopeVehicle: wref<VehicleObject>;
  private let m_exitedVehicle: wref<VehicleObject>;
  private let m_nativeRefreshID: DelayID;
  private let m_nativeRefreshArmed: Bool;
  private let m_nativeRefreshGeneration: Int32;
  private let m_introVehicle: wref<VehicleObject>;
  private let m_introStationIndex: Int32;
  private let m_introCustom: Bool;
  private let m_introKnown: Bool;
  private let m_introID: DelayID;
  private let m_introArmed: Bool;
  private let m_introGeneration: Int32;

  public static func Get() -> ref<AWRadioDashboardService> {
    return GameInstance
      .GetScriptableServiceContainer()
      .GetService(n"AWRadioFramework.AWRadioDashboardService") as AWRadioDashboardService;
  }

  public static func IsEnabled() -> Bool {
    let settings = AWRadioFrameworkSettings.Get();
    if !IsDefined(settings) {
      return true;
    }
    return settings.IsDashboardNowPlayingEnabled();
  }

  public static func IsIntroductionEnabled() -> Bool {
    let settings = AWRadioFrameworkSettings.Get();
    return !IsDefined(settings) || settings.IsDashboardStationIntroductionEnabled();
  }

  public static func ApplyIntroductionSetting(enabled: Bool) -> Void {
    let dashboard = AWRadioDashboardService.Get();
    if !IsDefined(dashboard) {
      return;
    }
    if !enabled {
      dashboard.CancelStationIntroduction();
      if AWRadioDashboardService.IsEnabled() {
        dashboard.RefreshControllers(n"mod-settings");
      }
    }
  }

  private func CancelStationIntroduction() -> Void {
    let delaySystem: ref<DelaySystem>;
    this.m_introGeneration += 1;
    if this.m_introArmed {
      delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
      if IsDefined(delaySystem) {
        delaySystem.CancelCallback(this.m_introID);
      }
      this.m_introArmed = false;
    }
  }

  private func ResetStationIntroduction() -> Void {
    this.CancelStationIntroduction();
    this.m_introKnown = false;
    this.m_introVehicle = null;
  }

  public func ClearStationIntroduction(vehicle: wref<VehicleObject>) -> Void {
    if this.m_introKnown && Equals(this.m_introVehicle, vehicle) {
      this.ResetStationIntroduction();
    }
  }

  public func ObserveStationIntroduction(vehicle: wref<VehicleObject>, index: Int32, customStation: Bool, source: CName, label: String) -> Bool {
    let delaySystem: ref<DelaySystem>;
    let callback: ref<AWRadioDashboardIntroductionCallback>;
    if !this.m_introKnown || NotEquals(this.m_introVehicle, vehicle)
      || NotEquals(this.m_introStationIndex, index) || NotEquals(this.m_introCustom, customStation) {
      this.CancelStationIntroduction();
      this.m_introKnown = true;
      this.m_introVehicle = vehicle;
      this.m_introStationIndex = index;
      this.m_introCustom = customStation;
      if AWRadioDashboardService.IsIntroductionEnabled() && NotEquals(source, n"mod-settings") && NotEquals(label, "") {
        delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
        if IsDefined(delaySystem) {
          callback = AWRadioDashboardIntroductionCallback.Create(this, this.m_introGeneration);
          this.m_introID = delaySystem.DelayCallback(callback, 3.0, false);
          this.m_introArmed = true;
        }
      }
    }
    return this.m_introArmed && AWRadioDashboardService.IsIntroductionEnabled();
  }

  public func CompleteStationIntroduction(generation: Int32) -> Void {
    let player = GetPlayer(GetGameInstance());
    if NotEquals(generation, this.m_introGeneration) || !this.m_introArmed {
      return;
    }
    this.m_introArmed = false;
    if !AWRadioDashboardService.IsEnabled() || !AWRadioDashboardService.IsIntroductionEnabled()
      || !IsDefined(player) || !IsDefined(this.m_introVehicle)
      || NotEquals(GetMountedVehicle(player), this.m_introVehicle) {
      this.ResetStationIntroduction();
      return;
    }
    this.RefreshControllers(n"station-introduction-complete");
  }

  public static func ApplySetting(enabled: Bool) -> Void {
    let dashboard = AWRadioDashboardService.Get();
    if !IsDefined(dashboard) {
      return;
    }
    if !enabled {
      dashboard.ResetStationIntroduction();
      dashboard.CancelNativeRefresh();
      dashboard.RestoreControllers(n"mod-settings");
      return;
    }
    dashboard.RefreshControllers(n"mod-settings");
    AWRadioDashboardService.ScheduleNativeRefresh(n"mod-settings");
  }

  private cb func OnLoad() -> Void {
    GameInstance.GetCallbackSystem().RegisterCallback(
      n"Session/BeforeEnd", this, n"OnSessionBeforeEnd"
    );
  }

  private cb func OnSessionBeforeEnd(event: ref<GameSessionEvent>) -> Void {
    this.ReleaseVehicleScope(n"session-end");
    this.m_exitedVehicle = null;
  }

  private func ReleaseVehicleScope(source: CName) -> Void {
    this.ResetStationIntroduction();
    this.CancelNativeRefresh();
    this.RestoreControllers(source);
    ArrayClear(this.m_controllers);
    this.m_scopeVehicle = null;
  }

  public func IsMountedOwner(vehicle: wref<VehicleObject>) -> Bool {
    let player = GetPlayer(GetGameInstance());
    return IsDefined(player) && IsDefined(vehicle)
      && Equals(GetMountedVehicle(player), vehicle)
      && NotEquals(this.m_exitedVehicle, vehicle);
  }

  public func Register(controller: wref<RadioLogicController>, vehicle: wref<VehicleObject>) -> Bool {
    let i = 0;
    if !IsDefined(controller) || !this.IsMountedOwner(vehicle) || !controller.AWRadioTraceMatchesVehicle(vehicle) {
      return false;
    }
    if NotEquals(this.m_scopeVehicle, vehicle) {
      this.ReleaseVehicleScope(n"scope-switch");
      this.m_scopeVehicle = vehicle;
    }
    while i < ArraySize(this.m_controllers) {
      if Equals(this.m_controllers[i], controller) {
        return true;
      }
      i += 1;
    }
    ArrayPush(this.m_controllers, controller);
    return true;
  }

  public func Unregister(controller: wref<RadioLogicController>) -> Void {
    let retained: array<wref<RadioLogicController>>;
    let existing: wref<RadioLogicController>;
    let previous = ArraySize(this.m_controllers);
    let i = 0;
    while i < previous {
      existing = this.m_controllers[i];
      if IsDefined(existing) && NotEquals(existing, controller) {
        ArrayPush(retained, existing);
      }
      i += 1;
    }
    if ArraySize(retained) == previous {
      return;
    }
    this.m_controllers = retained;
    if ArraySize(this.m_controllers) == 0 {
      this.CancelNativeRefresh();
    }
  }

  public static func BeginMount() -> Void {
    let service = AWRadioDashboardService.Get();
    if IsDefined(service) {
      service.m_exitedVehicle = null;
    }
  }

  public static func ReleaseMountedVehicle(vehicle: wref<VehicleObject>) -> Void {
    let service = AWRadioDashboardService.Get();
    if !IsDefined(service) || !IsDefined(vehicle) {
      return;
    }
    if IsDefined(service.m_scopeVehicle) && NotEquals(service.m_scopeVehicle, vehicle) {
      return;
    }
    service.m_exitedVehicle = vehicle;
    service.ReleaseVehicleScope(n"vehicle-unmount");
  }

  public static func Refresh(source: CName, opt songKey: CName) -> Void {
    let service = AWRadioDashboardService.Get();
    if IsDefined(service) && AWRadioDashboardService.IsEnabled() {
      service.RefreshControllers(source, songKey);
      if Equals(source, n"vehicle-mount") {
        AWRadioDashboardService.ScheduleNativeRefresh(source);
      }
    }
  }

  public func RefreshControllers(source: CName, opt songKey: CName) -> Void {
    let retained: array<wref<RadioLogicController>>;
    let controller: wref<RadioLogicController>;
    let mounted = this.m_scopeVehicle;
    let i = 0;
    if ArraySize(this.m_controllers) == 0 {
      return;
    }
    if !this.IsMountedOwner(mounted) {
      this.ReleaseVehicleScope(n"scope-owner-lost");
      return;
    }
    while i < ArraySize(this.m_controllers) {
      controller = this.m_controllers[i];
      if IsDefined(controller) && controller.AWRadioTraceMatchesVehicle(mounted) {
        controller.AWRadioRefreshDashboard(source, songKey);
        ArrayPush(retained, controller);
      }
      i += 1;
    }
    this.m_controllers = retained;
  }

  public static func NativeSongChanged(songKey: CName, source: CName) -> Void {
    let dashboard = AWRadioDashboardService.Get();
    let player = GetPlayer(GetGameInstance());
    let vehicle: wref<VehicleObject>;
    if !AWRadioDashboardService.IsEnabled() || !IsDefined(dashboard) || !IsDefined(player) || ArraySize(dashboard.m_controllers) == 0 {
      return;
    }
    vehicle = GetMountedVehicle(player);
    if !IsDefined(vehicle) || !vehicle.IsRadioReceiverActive() {
      return;
    }
    dashboard.RefreshControllers(source, songKey);
  }

  public static func ScheduleNativeRefresh(source: CName) -> Void {
    let dashboard = AWRadioDashboardService.Get();
    let player = GetPlayer(GetGameInstance());
    let vehicle: wref<VehicleObject>;
    let delaySystem: ref<DelaySystem>;
    let callback: ref<AWRadioDashboardNativeRefreshCallback>;
    if !AWRadioDashboardService.IsEnabled() || !IsDefined(dashboard) || !IsDefined(player) {
      return;
    }
    vehicle = GetMountedVehicle(player);
    if !dashboard.IsMountedOwner(vehicle) || NotEquals(dashboard.m_scopeVehicle, vehicle)
      || ArraySize(dashboard.m_controllers) == 0 || dashboard.m_nativeRefreshArmed {
      return;
    }
    delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
    if !IsDefined(delaySystem) {
      return;
    }
    dashboard.CancelNativeRefresh();
    callback = AWRadioDashboardNativeRefreshCallback.Create(dashboard, vehicle, dashboard.m_nativeRefreshGeneration);
    dashboard.m_nativeRefreshID = delaySystem.DelayCallback(callback, 0.35, false);
    dashboard.m_nativeRefreshArmed = true;
  }

  private func CancelNativeRefresh() -> Void {
    let delaySystem: ref<DelaySystem>;
    this.m_nativeRefreshGeneration += 1;
    if this.m_nativeRefreshArmed {
      delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
      if IsDefined(delaySystem) {
        delaySystem.CancelCallback(this.m_nativeRefreshID);
      }
      this.m_nativeRefreshArmed = false;
    }
  }

  public func CompleteNativeRefresh(vehicle: wref<VehicleObject>, generation: Int32) -> Void {
    let player = GetPlayer(GetGameInstance());
    if NotEquals(generation, this.m_nativeRefreshGeneration) || !this.m_nativeRefreshArmed {
      return;
    }
    this.m_nativeRefreshArmed = false;
    if AWRadioDashboardService.IsEnabled() && IsDefined(player) && this.IsMountedOwner(vehicle)
      && Equals(this.m_scopeVehicle, vehicle) && ArraySize(this.m_controllers) > 0 {
      this.RefreshControllers(n"native-settled");
    }
  }

  public static func RestoreAll(source: CName) -> Void {
    let service = AWRadioDashboardService.Get();
    if IsDefined(service) {
      service.ResetStationIntroduction();
      service.CancelNativeRefresh();
      service.RestoreControllers(source);
    }
  }

  public func RestoreControllers(source: CName) -> Void {
    let controller: wref<RadioLogicController>;
    let i = 0;

    while i < ArraySize(this.m_controllers) {
      controller = this.m_controllers[i];
      if IsDefined(controller) {
        controller.AWRadioRestoreDashboard(source);
      }
      i += 1;
    }
  }
}

public abstract class AWRadioDashboardText {
  public static func ResolveWidget(
    controller: ref<RadioLogicController>,
    out widget: inkTextRef
  ) -> Bool {
    let controllerClass: ref<ReflectionClass>;
    let property: ref<ReflectionProp>;
    let owner: Variant;

    if !IsDefined(controller) {
      return false;
    }

    owner = ToVariant(controller);
    controllerClass = Reflection.GetClassOf(owner, true);
    if !IsDefined(controllerClass) {
      return false;
    }

    property = controllerClass.GetProperty(n"radioTextWidget");
    if !IsDefined(property) {
      return false;
    }

    widget = FromVariant<inkTextRef>(property.GetValue(owner));
    return inkWidgetRef.IsValid(widget);
  }
}

@addField(RadioLogicController)
private let m_awDashboardVehicle: wref<VehicleObject>;

@addField(RadioLogicController)
private let m_awDashboardBB: wref<IBlackboard>;

@addField(RadioLogicController)
private let m_awDashboardTitle: String;

@addField(RadioLogicController)
private let m_awDashboardTextWidget: wref<inkText>;

@addField(RadioLogicController)
private let m_awDashboardRendered: String;

@addField(RadioLogicController)
private let m_awDashboardScrollOverride: Bool;

@addField(RadioLogicController)
private let m_awDashboardOriginalOverflow: textOverflowPolicy;

@addField(RadioLogicController)
private let m_awDashboardOriginalAlignment: textHorizontalAlignment;

@addField(RadioLogicController)
private let m_awDashboardClip: ref<inkScrollArea>;

@addField(RadioLogicController)
private let m_awDashboardClipParent: wref<inkCompoundWidget>;

@addField(RadioLogicController)
private let m_awDashboardClipIndex: Int32;

@addField(RadioLogicController)
private let m_awDashboardClipLayout: inkWidgetLayout;

@addField(RadioLogicController)
private let m_awDashboardClipSizeRule: inkESizeRule;

@addField(RadioLogicController)
private let m_awDashboardClipTransform: inkUITransform;

@addField(RadioLogicController)
private let m_awDashboardClipPivot: Vector2;

@addMethod(RadioLogicController)
private func AWRadioReleaseDashboardClip(text: wref<inkText>) -> Void {
  let parent = this.m_awDashboardClipParent;
  let viewport = this.m_awDashboardClip;
  if IsDefined(viewport) && IsDefined(parent) && IsDefined(text) {
    text.Reparent(parent, this.m_awDashboardClipIndex);
    text.SetLayout(this.m_awDashboardClipLayout);
    text.SetSizeRule(this.m_awDashboardClipSizeRule);
    text.SetRenderTransformPivot(this.m_awDashboardClipPivot);
    text.SetTranslation(this.m_awDashboardClipTransform.translation);
    text.SetScale(this.m_awDashboardClipTransform.scale);
    text.SetShear(this.m_awDashboardClipTransform.shear);
    text.SetRotation(this.m_awDashboardClipTransform.rotation);
    parent.RemoveChild(viewport);
  } else {
    if IsDefined(viewport) && IsDefined(parent) && !IsDefined(text) {
      parent.RemoveChild(viewport);
    }
  }
  this.m_awDashboardClip = null;
  this.m_awDashboardClipParent = null;
}

@addMethod(RadioLogicController)
private func AWRadioInstallDashboardClip(text: ref<inkText>) -> Bool {
  let parent = text.GetParentWidget() as inkCompoundWidget;
  let textWidget: wref<inkWidget> = text;
  let viewport: ref<inkScrollArea>;
  let content: ref<inkCanvas>;
  let widget: inkTextRef;
  let size = text.GetSize();
  let index = 0;
  if IsDefined(this.m_awDashboardClip) {
    return true;
  }
  if !IsDefined(parent) || size.X <= 0.0 || size.Y <= 0.0 {
    return false;
  }
  while index < parent.GetNumChildren() && NotEquals(parent.GetWidgetByIndex(index), textWidget) {
    index += 1;
  }
  if index >= parent.GetNumChildren() {
    return false;
  }
  this.m_awDashboardClipParent = parent;
  this.m_awDashboardClipIndex = index;
  this.m_awDashboardClipLayout = text.layout;
  this.m_awDashboardClipSizeRule = text.GetSizeRule();
  this.m_awDashboardClipTransform = text.renderTransform;
  this.m_awDashboardClipPivot = text.GetRenderTransformPivot();

  viewport = new inkScrollArea();
  viewport.SetName(n"AWRadioDashboardClip");
  viewport.SetLayout(this.m_awDashboardClipLayout);
  viewport.SetPadding(0.0, 0.0, 0.0, 0.0);
  viewport.SetSize(size);
  viewport.SetSizeRule(this.m_awDashboardClipSizeRule);
  viewport.SetSizeCoefficient(text.GetSizeCoefficient());
  viewport.SetFitToContent(false);
  viewport.SetFitToContentDirection(inkFitToContentDirection.None);
  viewport.SetUseInternalMask(true);
  viewport.SetConstrainContentPosition(true);
  viewport.SetInteractive(false);
  viewport.SetRenderTransformPivot(this.m_awDashboardClipPivot);
  viewport.SetTranslation(this.m_awDashboardClipTransform.translation);
  viewport.SetScale(this.m_awDashboardClipTransform.scale);
  viewport.SetShear(this.m_awDashboardClipTransform.shear);
  viewport.SetRotation(this.m_awDashboardClipTransform.rotation);
  content = new inkCanvas();
  content.SetName(n"AWRadioDashboardClipContent");
  content.SetAnchor(inkEAnchor.TopLeft);
  content.SetAnchorPoint(0.0, 0.0);
  content.SetSize(size);
  content.SetFitToContent(false);
  content.SetInteractive(false);
  content.Reparent(viewport);
  viewport.Reparent(parent, index);
  this.m_awDashboardClip = viewport;

  text.Reparent(content);
  text.SetAnchor(inkEAnchor.TopLeft);
  text.SetAnchorPoint(0.0, 0.0);
  text.SetMargin(0.0, 0.0, 0.0, 0.0);
  text.SetHAlign(inkEHorizontalAlign.Left);
  text.SetVAlign(inkEVerticalAlign.Top);
  text.SetSizeRule(inkESizeRule.Fixed);
  text.SetRenderTransformPivot(0.0, 0.0);
  text.SetTranslation(0.0, 0.0);
  text.SetScale(Vector2(1.0, 1.0));
  text.SetShear(Vector2(0.0, 0.0));
  text.SetRotation(0.0);
  if !AWRadioDashboardText.ResolveWidget(this, widget) || NotEquals(inkWidgetRef.Get(widget), textWidget) || !viewport.GetUseInternalMask() {
    this.AWRadioReleaseDashboardClip(text);
    return false;
  }
  return true;
}

@addField(RadioLogicController)
private let m_awDashboardCompactPositionOverride: Bool;

@addField(RadioLogicController)
private let m_awDashboardCompactOriginalMargin: inkMargin;

@addField(RadioLogicController)
private let m_awDashboardCompactOriginalPivot: Vector2;

@addMethod(RadioLogicController)
private func AWRadioReleaseDashboardScroll() -> Void {
  let text = this.m_awDashboardTextWidget;
  if this.m_awDashboardCompactPositionOverride {
    if IsDefined(text) {
      text.SetMargin(this.m_awDashboardCompactOriginalMargin);
      text.SetRenderTransformPivot(this.m_awDashboardCompactOriginalPivot);
    }
    this.m_awDashboardCompactPositionOverride = false;
  }
  this.AWRadioReleaseDashboardClip(text);
  if this.m_awDashboardScrollOverride && IsDefined(text) {
    text.EnableAutoScroll(true);
    text.textOverflowPolicy = this.m_awDashboardOriginalOverflow;
    text.SetHorizontalAlignment(this.m_awDashboardOriginalAlignment);
  }
  this.m_awDashboardScrollOverride = false;
}

@addField(RadioLogicController)
private let m_awDashboardMarqueeText: String;

@addField(RadioLogicController)
private let m_awDashboardMarqueeWindow: Int32;

@addField(RadioLogicController)
private let m_awDashboardMarqueeOffset: Int32;

@addField(RadioLogicController)
private let m_awDashboardMarqueeID: DelayID;

@addField(RadioLogicController)
private let m_awDashboardMarqueeArmed: Bool;

@addField(RadioLogicController)
private let m_awDashboardMarqueeGeneration: Int32;

@addField(RadioLogicController)
private let m_awDashboardWidthBudget: Float;

@addField(RadioLogicController)
private let m_awDashboardGlyphSize: Float;

@addField(RadioLogicController)
private let m_awDashboardGlyphTracking: Float;

@addField(RadioLogicController)
private let m_awDashboardGlyphCase: textLetterCase;

@addMethod(RadioLogicController)
private func AWRadioPrepareCompactDashboardPosition(text: ref<inkText>) -> Void {
  let margin: inkMargin;
  let pivot: Vector2;
  if this.m_awDashboardCompactPositionOverride {
    return;
  }
  this.m_awDashboardCompactOriginalMargin = text.GetMargin();
  this.m_awDashboardCompactOriginalPivot = text.GetRenderTransformPivot();
  margin = this.m_awDashboardCompactOriginalMargin;
  pivot = this.m_awDashboardCompactOriginalPivot;
  margin.left = 103.480484;
  pivot.X = 0.0;
  text.SetMargin(margin);
  text.SetRenderTransformPivot(pivot);
  this.m_awDashboardCompactPositionOverride = true;
}

@addMethod(RadioLogicController)
private func AWRadioPrepareAdaptiveDashboard(text: ref<inkText>) -> Void {
  let parent = text.GetParentWidget();
  let widgetScale: Vector2 = text.GetScale();
  let parentSize: Vector2;
  let scale = AbsF(widgetScale.X);
  let font = text.GetFontSize();
  let margin = text.GetMargin();
  let parentWidth: Float;
  let available: Float;
  let anchor = text.GetAnchor();

  this.m_awDashboardWidthBudget = 260.0;
  if !(scale >= 0.2 && scale <= 4.0) {
    scale = 1.0;
  }
  this.m_awDashboardGlyphCase = text.GetLetterCase();
  if IsDefined(parent) {
    parentSize = parent.GetSize();
    parentWidth = parentSize.X;
    available = parentWidth - MaxF(margin.left, 0.0) - MaxF(margin.right, 0.0);
    if Equals(text.GetName(), n"text_radio") && font == 60 && Equals(parent.GetName(), n"inkCanvasWidget7") {
      scale = 0.5;
      this.AWRadioPrepareCompactDashboardPosition(text);
      this.m_awDashboardWidthBudget = 440.0;
    } else {
      if Equals(parent.GetName(), n"radio_station_panel") && parentWidth < 100.0 {
        this.m_awDashboardWidthBudget = 150.0;
      } else {
        if parentWidth >= 100.0 && available >= 100.0
          && (Equals(anchor, inkEAnchor.TopLeft) || Equals(anchor, inkEAnchor.BottomLeft)
            || Equals(anchor, inkEAnchor.CenterLeft) || Equals(anchor, inkEAnchor.TopCenter)) {
          this.m_awDashboardWidthBudget = ClampF(available * 0.90, 100.0, 340.0);
        }
      }
    }
  }
  this.m_awDashboardGlyphSize = MaxF(Cast<Float>(font), 1.0) * scale;
  this.m_awDashboardGlyphTracking = MaxF(Cast<Float>(text.GetTracking()), 0.0) * scale;
}

@addMethod(RadioLogicController)
private func AWRadioAdaptiveDashboardFrame(value: String, offset: Int32) -> String {
  let length = UTF8StrLen(value);
  let count = 0;
  let used: Float;
  let glyph: String;
  let factor: Float;
  let width: Float;
  while count < 30 && offset + count < length {
    glyph = UTF8StrMid(value, offset + count, 1);
    if Equals(this.m_awDashboardGlyphCase, textLetterCase.UpperCase) {
      glyph = StrUpper(glyph);
    } else {
      if Equals(this.m_awDashboardGlyphCase, textLetterCase.LowerCase) {
        glyph = StrLower(glyph);
      }
    }
    factor = 0.62;
    if StrContains(" ilI.,:;!|'`-", glyph) {
      factor = 0.36;
    } else {
      if StrContains("MWmw@%&#", glyph) || StrLen(glyph) > 1 {
        factor = 0.95;
      } else {
        if StrContains("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", glyph) {
          factor = 0.72;
        }
      }
    }
    width = this.m_awDashboardGlyphSize * factor + this.m_awDashboardGlyphTracking;
    if count > 0 && used + width > this.m_awDashboardWidthBudget {
      break;
    }
    used += width;
    count += 1;
  }
  return UTF8StrMid(value, offset, count);
}

@addMethod(RadioLogicController)
private func AWRadioCancelDashboardMarquee() -> Void {
  let delaySystem: ref<DelaySystem>;
  this.m_awDashboardMarqueeGeneration += 1;
  if this.m_awDashboardMarqueeArmed {
    delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
    if IsDefined(delaySystem) {
      delaySystem.CancelCallback(this.m_awDashboardMarqueeID);
    }
    this.m_awDashboardMarqueeArmed = false;
  }
  this.m_awDashboardMarqueeWindow = 0;
  this.m_awDashboardMarqueeOffset = 0;
  this.m_awDashboardMarqueeText = "";
  this.m_awDashboardWidthBudget = 0.0;
  this.m_awDashboardGlyphSize = 0.0;
  this.m_awDashboardGlyphTracking = 0.0;
}

@addMethod(RadioLogicController)
private func AWRadioQueueDashboardMarquee(delay: Float) -> Void {
  let delaySystem = GameInstance.GetDelaySystem(GetGameInstance());
  let callback: ref<AWRadioDashboardMarqueeCallback>;
  if !IsDefined(delaySystem) || this.m_awDashboardMarqueeArmed || this.m_awDashboardMarqueeWindow <= 0 {
    return;
  }
  callback = AWRadioDashboardMarqueeCallback.Create(this, this.m_awDashboardMarqueeGeneration);
  this.m_awDashboardMarqueeID = delaySystem.DelayCallback(callback, delay, false);
  this.m_awDashboardMarqueeArmed = true;
}

@addMethod(RadioLogicController)
private func AWRadioRenderDashboardText(widget: inkTextRef, value: String) -> Void {
  if NotEquals(inkTextRef.GetText(widget), value) {
    inkTextRef.SetText(widget, value);
  }
  this.m_awDashboardRendered = value;
}

@addMethod(RadioLogicController)
public func AWRadioAdvanceDashboardMarquee(generation: Int32) -> Void {
  let player = GetPlayer(GetGameInstance());
  let widget: inkTextRef;
  let value: String;
  let cycleLength: Int32;
  let dashboard = AWRadioDashboardService.Get();
  if NotEquals(generation, this.m_awDashboardMarqueeGeneration) || !this.m_awDashboardMarqueeArmed {
    return;
  }
  this.m_awDashboardMarqueeArmed = false;
  if !AWRadioDashboardService.IsEnabled() || !IsDefined(player) || !IsDefined(dashboard) || !IsDefined(this.m_awDashboardBB)
    || !dashboard.IsMountedOwner(this.m_awDashboardVehicle)
    || (!this.m_awDashboardBB.GetBool(GetAllBlackboardDefs().Vehicle.VehRadioState)
      && !this.m_awDashboardVehicle.IsRadioReceiverActive())
    || !AWRadioDashboardText.ResolveWidget(this, widget)
    || NotEquals(inkWidgetRef.Get(widget) as inkText, this.m_awDashboardTextWidget) {
    this.AWRadioRestoreDashboard(n"marquee-owner-lost");
    return;
  }
  if this.m_awDashboardMarqueeWindow <= 0 || Equals(this.m_awDashboardTitle, "") {
    return;
  }
  cycleLength = UTF8StrLen(this.m_awDashboardTitle) + 3;
  this.m_awDashboardMarqueeOffset += 1;
  if this.m_awDashboardMarqueeOffset >= cycleLength {
    this.m_awDashboardMarqueeOffset = 0;
  }
  if this.m_awDashboardWidthBudget > 0.0 {
    value = this.AWRadioAdaptiveDashboardFrame(this.m_awDashboardMarqueeText, this.m_awDashboardMarqueeOffset);
  } else {
    value = UTF8StrMid(this.m_awDashboardMarqueeText, this.m_awDashboardMarqueeOffset, this.m_awDashboardMarqueeWindow);
  }
  this.AWRadioRenderDashboardText(widget, value);
  this.AWRadioQueueDashboardMarquee(0.32);
}

@addMethod(RadioLogicController)
private func AWRadioApplyDashboardTitle(widget: inkTextRef, title: String, station: CName) -> Void {
  let text = inkWidgetRef.Get(widget) as inkText;
  let window: Int32;
  let value: String;
  let semimaru: Bool;
  let cycle: String;
  let threshold: Int32;
  let legacyWideLayout: Bool;
  if !IsDefined(text) {
    return;
  }
  semimaru = Equals(this.m_awDashboardVehicle.GetRecordID(), t"Vehicle.v_sport1_yaiba_semimaru_player");
  if NotEquals(this.m_awDashboardTextWidget, text) {
    this.AWRadioReleaseDashboardScroll();
  }
  if semimaru && (Equals(text.textOverflowPolicy, textOverflowPolicy.AutoScroll) || Equals(text.textOverflowPolicy, textOverflowPolicy.PingPongScroll)) {
    if !this.m_awDashboardScrollOverride {
      this.m_awDashboardOriginalOverflow = text.textOverflowPolicy;
      this.m_awDashboardOriginalAlignment = text.GetHorizontalAlignment();
      this.m_awDashboardScrollOverride = true;
    }
    text.EnableAutoScroll(false);
    text.textOverflowPolicy = textOverflowPolicy.None;
    text.SetHorizontalAlignment(textHorizontalAlignment.Left);
    this.m_awDashboardTitle = "";
  }
  if Equals(this.m_awDashboardTitle, title) && Equals(this.m_awDashboardTextWidget, text) {
    this.AWRadioRenderDashboardText(widget, this.m_awDashboardRendered);
    return;
  }
  this.AWRadioCancelDashboardMarquee();
  this.m_awDashboardTitle = title;
  this.m_awDashboardTextWidget = text;
  if Equals(text.textOverflowPolicy, textOverflowPolicy.AutoScroll) || Equals(text.textOverflowPolicy, textOverflowPolicy.PingPongScroll) {
    this.AWRadioRenderDashboardText(widget, title);
    return;
  }
  let parent = text.GetParentWidget();
  if IsDefined(parent) {
    legacyWideLayout = Equals(text.GetName(), n"track") && text.GetFontSize() == 50
      && Equals(parent.GetName(), n"5_radio");
  }
  if !semimaru && !legacyWideLayout && text.GetFitToContent() && text.GetFontSize() > 0 {
    this.AWRadioPrepareAdaptiveDashboard(text);
    value = this.AWRadioAdaptiveDashboardFrame(title, 0);
    this.AWRadioRenderDashboardText(widget, value);
    if Equals(value, title) {
      return;
    }
    this.m_awDashboardMarqueeWindow = 30;
    cycle = title + "   ";
    this.m_awDashboardMarqueeText = cycle;
    while UTF8StrLen(this.m_awDashboardMarqueeText) < UTF8StrLen(cycle) + this.m_awDashboardMarqueeWindow {
      this.m_awDashboardMarqueeText = this.m_awDashboardMarqueeText + cycle;
    }
    this.AWRadioQueueDashboardMarquee(1.0);
    return;
  }
  window = 30;
  threshold = window;
  if semimaru && this.m_awDashboardScrollOverride {
    threshold = 24;
    window = 24;
    if this.AWRadioInstallDashboardClip(text) {
      window = 40;
    }
  }
  if UTF8StrLen(title) <= threshold {
    this.AWRadioRenderDashboardText(widget, title);
    return;
  }
  this.m_awDashboardMarqueeWindow = window;
  if semimaru && this.m_awDashboardScrollOverride {
    cycle = title + "   ";
    this.m_awDashboardMarqueeText = cycle;
    while UTF8StrLen(this.m_awDashboardMarqueeText) < UTF8StrLen(cycle) + window {
      this.m_awDashboardMarqueeText = this.m_awDashboardMarqueeText + cycle;
    }
    value = UTF8StrLeft(this.m_awDashboardMarqueeText, window);
  } else {
    this.m_awDashboardMarqueeText = title + "   " + title;
    value = UTF8StrLeft(title, window);
  }
  this.AWRadioRenderDashboardText(widget, value);
  this.AWRadioQueueDashboardMarquee(1.0);
}

@addMethod(RadioLogicController)
public func AWRadioRestoreDashboard(source: CName) -> Void {
  let widget: inkTextRef;
  let station: CName;
  if Equals(this.m_awDashboardTitle, "") && !IsDefined(this.m_awDashboardTextWidget)
    && !IsDefined(this.m_awDashboardClip) && !this.m_awDashboardScrollOverride && !this.m_awDashboardMarqueeArmed {
    return;
  }
  this.AWRadioCancelDashboardMarquee();
  this.AWRadioReleaseDashboardScroll();
  if Equals(this.m_awDashboardTitle, "") {
    return;
  }
  if IsDefined(this.m_awDashboardBB)
    && AWRadioDashboardText.ResolveWidget(this, widget)
    && Equals(inkWidgetRef.Get(widget) as inkText, this.m_awDashboardTextWidget)
    && Equals(inkTextRef.GetText(widget), this.m_awDashboardRendered) {
    station = this.m_awDashboardBB.GetName(GetAllBlackboardDefs().Vehicle.VehRadioStationName);
    if (!IsNameValid(station) || Equals(station, n"None"))
      && IsDefined(this.m_awDashboardVehicle) && this.m_awDashboardVehicle.IsRadioReceiverActive() {
      station = this.m_awDashboardVehicle.GetRadioReceiverStationName();
    }
    inkTextRef.SetText(widget, NameToString(station));
  }
  this.m_awDashboardTitle = "";
  this.m_awDashboardRendered = "";
  this.m_awDashboardTextWidget = null;
}

@addMethod(vehicleUIGameController)
public func AWRadioIsDashboardStartupReady() -> Bool {
  if !this.m_UIEnabled {
    return false;
  }
  if !IsDefined(this.m_startAnimProxy) || this.m_startAnimProxy.IsLoadingFailed() {
    return true;
  }
  if this.m_startAnimProxy.IsLoading() || this.m_startAnimProxy.IsPlaying() || this.m_startAnimProxy.IsPaused() {
    return false;
  }
  return this.m_startAnimProxy.IsFinished()
    || (IsDefined(this.m_loopAnimProxy) && this.m_loopAnimProxy.IsPlaying());
}

@addField(RadioLogicController)
private let m_awDashboardBootParent: wref<vehicleUIGameController>;

@addMethod(RadioLogicController)
public func AWRadioRefreshDashboard(source: CName, opt songKey: CName) -> Void {
  let player = GetPlayer(GetGameInstance());
  let service: ref<AWRadioService>;
  let station: ref<AWRadioStationDefinition>;
  let stationName: CName;
  let trackName: CName;
  let receiverTrack: CName;
  let stationTrack: CName;
  let nativeIndex: Int32;
  let dashboardActive: Bool;
  let nativeActive: Bool;
  let title: String;
  let widget: inkTextRef;
  let origin: CName = n"";
  let dashboard = AWRadioDashboardService.Get();
  let introIndex: Int32 = -1;
  let introCustom: Bool;
  let introName: CName;
  let introLabel: String;

  if !IsDefined(dashboard) || !dashboard.IsMountedOwner(this.m_awDashboardVehicle)
    || !IsDefined(this.m_awDashboardBB) {
    return;
  }
  if !AWRadioDashboardService.IsEnabled() {
    this.AWRadioRestoreDashboard(source);
    return;
  }

  if !IsDefined(this.m_awDashboardBootParent) || !this.m_awDashboardBootParent.AWRadioIsDashboardStartupReady() {
    return;
  }

  dashboardActive = this.m_awDashboardBB.GetBool(GetAllBlackboardDefs().Vehicle.VehRadioState);
  nativeActive = this.m_awDashboardVehicle.IsRadioReceiverActive();
  if !dashboardActive && !nativeActive {
    if IsDefined(dashboard) {
      dashboard.ClearStationIntroduction(this.m_awDashboardVehicle);
    }
    this.AWRadioRestoreDashboard(source);
    return;
  }

  stationName = this.m_awDashboardBB.GetName(
    GetAllBlackboardDefs().Vehicle.VehRadioStationName
  );
  service = AWRadioService.Get();

  if dashboardActive && IsDefined(service) && service.HasActivePlayback() {
    station = service.FindStationByIndex(service.GetActiveStationIndex());
    if IsDefined(station) && (Equals(station.displayName, stationName)
      || (service.IsSyncToVehicleEnabled() && service.IsPlaybackRunning()
        && (nativeActive || service.CanEnforceMountedReceiverOwnership(this.m_awDashboardVehicle)))) {
      if NotEquals(station.displayName, stationName) {
        stationName = station.displayName;
      }
      title = service.GetCurrentTrackTitle();
      origin = n"custom";
      introIndex = station.index;
      introCustom = true;
      introLabel = NameToString(station.displayName);
    }
  }

  if Equals(origin, n"") && nativeActive {
    nativeIndex = Cast<Int32>(this.m_awDashboardVehicle.GetCurrentRadioIndex());
    receiverTrack = this.m_awDashboardVehicle.GetRadioReceiverTrackName();
    if nativeIndex >= 0 && nativeIndex < RadioStationDataProvider.GetStationsCount() {
      stationTrack = GetRadioStationCurrentTrackName(RadioStationDataProvider.GetStationNameByIndex(nativeIndex));
      introName = this.m_awDashboardVehicle.GetRadioReceiverStationName();
      if IsNameValid(introName) && NotEquals(introName, n"None") {
        introIndex = nativeIndex;
        introLabel = GetLocalizedTextByKey(introName);
        if Equals(introLabel, "") {
          introLabel = NameToString(introName);
        }
      }
    }
    trackName = songKey;
    if !IsNameValid(trackName) || Equals(trackName, n"None") {
      trackName = receiverTrack;
      if !IsNameValid(trackName) || Equals(trackName, n"None") {
        trackName = stationTrack;
      }
    }
    if IsNameValid(trackName) && NotEquals(trackName, n"None") {
      title = GetLocalizedTextByKey(trackName);
      origin = n"native";
    }
  }

  if !AWRadioDashboardText.ResolveWidget(this, widget) {
    if Equals(title, "") {
      this.AWRadioRestoreDashboard(source);
      return;
    }
    return;
  }

  if IsDefined(dashboard) && introIndex >= 0 {
    if dashboard.ObserveStationIntroduction(this.m_awDashboardVehicle, introIndex, introCustom, source, introLabel) && NotEquals(introLabel, "") {
      title = introLabel;
      origin = n"station-introduction";
    }
  }
  if Equals(title, "") {
    this.AWRadioRestoreDashboard(source);
    return;
  }

  this.AWRadioApplyDashboardTitle(widget, title, stationName);
}

@addMethod(RadioLogicController)
private func AWRadioAcquireMountedDashboard() -> Bool {
  let dashboard = AWRadioDashboardService.Get();
  return IsDefined(dashboard) && IsDefined(this.m_awDashboardBB)
    && dashboard.Register(this, this.m_awDashboardVehicle);
}

@wrapMethod(RadioLogicController)
public func RegisterCallbacks(
  vehicle: wref<VehicleObject>,
  vehBB: wref<IBlackboard>,
  gameController: wref<vehicleUIGameController>
) {
  let dashboard = AWRadioDashboardService.Get();
  let widget: inkTextRef;
  let reuseDisplay: Bool;

  reuseDisplay = IsDefined(dashboard) && dashboard.IsMountedOwner(vehicle) && IsDefined(vehBB)
    && Equals(this.m_awDashboardVehicle, vehicle)
    && Equals(this.m_awDashboardBB, vehBB)
    && IsDefined(this.m_awDashboardTextWidget)
    && AWRadioDashboardText.ResolveWidget(this, widget)
    && Equals(inkWidgetRef.Get(widget) as inkText, this.m_awDashboardTextWidget);
  if !reuseDisplay && (IsDefined(this.m_awDashboardTextWidget) || IsDefined(this.m_awDashboardClip) || this.m_awDashboardMarqueeArmed) {
    this.AWRadioRestoreDashboard(n"register-rebind");
  }
  if IsDefined(dashboard) && NotEquals(this.m_awDashboardVehicle, vehicle) {
    dashboard.Unregister(this);
  }
  this.m_awDashboardBootParent = gameController;
  this.m_awDashboardVehicle = vehicle;
  this.m_awDashboardBB = vehBB;
  wrappedMethod(vehicle, vehBB, gameController);
  if this.AWRadioAcquireMountedDashboard() {
    this.AWRadioRefreshDashboard(n"register");
    AWRadioDashboardService.ScheduleNativeRefresh(n"dashboard-register");
  }
}

@wrapMethod(vehicleUIGameController)
protected cb func OnStartAnimFinished(anim: ref<inkAnimProxy>) -> Bool {
  let result = wrappedMethod(anim);
  let player = GetPlayer(GetGameInstance());
  let vehicle: wref<VehicleObject> = this.GetOwnerEntity() as VehicleObject;
  if IsDefined(player) && IsDefined(vehicle) && Equals(GetMountedVehicle(player), vehicle) {
    AWRadioDashboardService.Refresh(n"dashboard-boot-finished");
    AWRadioDashboardService.ScheduleNativeRefresh(n"dashboard-boot-finished");
  }
  return result;
}

@wrapMethod(RadioLogicController)
private final func InternalUnregisterCallbacks() {
  let dashboard = AWRadioDashboardService.Get();

  if IsDefined(this.m_awDashboardTextWidget) || IsDefined(this.m_awDashboardClip) || this.m_awDashboardMarqueeArmed {
    this.AWRadioRestoreDashboard(n"unregister");
  }
  if IsDefined(dashboard) {
    dashboard.Unregister(this);
  }
  this.m_awDashboardVehicle = null;
  this.m_awDashboardBB = null;
  this.m_awDashboardBootParent = null;
  wrappedMethod();
}

@wrapMethod(RadioLogicController)
public final func OnRadioStateChanged(state: Bool) {
  wrappedMethod(state);
  if !this.AWRadioAcquireMountedDashboard() {
    return;
  }
  if state {
    this.AWRadioRefreshDashboard(n"radio-on");
    AWRadioDashboardService.ScheduleNativeRefresh(n"radio-on");
  } else {
    AWRadioDashboardService.RestoreAll(n"radio-off");
  }
}

@wrapMethod(RadioLogicController)
public final func OnRadioNameChanged(station: CName) {
  let displayStation: CName = station;
  let dashboard = AWRadioDashboardService.Get();
  let service: ref<AWRadioService>;
  let customStation: ref<AWRadioStationDefinition>;

  if IsDefined(dashboard) && dashboard.IsMountedOwner(this.m_awDashboardVehicle)
    && AWRadioDashboardService.IsEnabled()
    && IsDefined(this.m_awDashboardBB)
    && IsDefined(this.m_awDashboardBootParent)
    && !this.m_awDashboardBootParent.AWRadioIsDashboardStartupReady()
    && this.m_awDashboardBB.GetBool(GetAllBlackboardDefs().Vehicle.VehRadioState)
    && !this.m_awDashboardVehicle.IsRadioReceiverActive() {
    service = AWRadioService.Get();
    if IsDefined(service) && service.IsSyncToVehicleEnabled() && service.IsPlaybackRunning()
      && service.CanEnforceMountedReceiverOwnership(this.m_awDashboardVehicle) {
      customStation = service.FindStationByIndex(service.GetActiveStationIndex());
      if IsDefined(customStation) && IsNameValid(customStation.displayName)
        && NotEquals(customStation.displayName, n"None") && NotEquals(station, customStation.displayName) {
        displayStation = customStation.displayName;
      }
    }
  }
  wrappedMethod(displayStation);
  if this.AWRadioAcquireMountedDashboard() {
    this.AWRadioRefreshDashboard(n"station-name");
    AWRadioDashboardService.ScheduleNativeRefresh(n"station-name");
  }
}

@wrapMethod(VehicleSummonWidgetGameController)
protected cb func OnVehicleRadioSongChanged(evt: ref<VehicleRadioSongChanged>) -> Bool {
  let result = wrappedMethod(evt);
  if IsDefined(evt) && IsNameValid(evt.radioSongName) && NotEquals(evt.radioSongName, n"None") {
    AWRadioDashboardService.NativeSongChanged(evt.radioSongName, n"song-ui-event");
  } else {
    AWRadioDashboardService.Refresh(n"song-ui-event");
  }
  return result;
}

@wrapMethod(VehicleRadioPopupGameController)
protected cb func OnVehicleRadioSongChanged(evt: ref<VehicleRadioSongChanged>) -> Bool {
  let result = wrappedMethod(evt);
  if IsDefined(evt) && IsNameValid(evt.radioSongName) && NotEquals(evt.radioSongName, n"None") {
    AWRadioDashboardService.NativeSongChanged(evt.radioSongName, n"popup-song-event");
  }
  return result;
}

@wrapMethod(PlayerPuppet)
protected cb func OnVehicleRadioStationChanged(evt: ref<VehicleRadioStationChanged>) -> Bool {
  let result = wrappedMethod(evt);
  let vehicle = GetMountedVehicle(this);
  if IsDefined(evt) && IsDefined(vehicle) {
    if evt.isActive && vehicle.IsRadioReceiverActive() && Equals(evt.radioIndex, vehicle.GetCurrentRadioIndex()) && IsNameValid(evt.radioSongName) && NotEquals(evt.radioSongName, n"None") {
      AWRadioDashboardService.NativeSongChanged(evt.radioSongName, n"native-station-event");
    }
    AWRadioDashboardService.ScheduleNativeRefresh(n"native-station-event");
  }
  return result;
}

@wrapMethod(VehicleComponent)
protected cb func OnVehicleRadioEvent(evt: ref<VehicleRadioEvent>) -> Bool {
  let result = wrappedMethod(evt);
  let player = GetPlayer(GetGameInstance());
  if IsDefined(player) && IsDefined(evt) && IsDefined(this.GetVehicle()) && Equals(GetMountedVehicle(player), this.GetVehicle()) && (evt.toggle || evt.setStation) {
    AWRadioDashboardService.ScheduleNativeRefresh(n"native-selection");
  }
  return result;
}

@wrapMethod(RadioHotkeyController)
protected cb func OnVehicleRadioEvent(evt: ref<UIVehicleRadioEvent>) -> Bool {
  let result = wrappedMethod(evt);
  let player = GetPlayer(GetGameInstance());
  if IsDefined(player) && IsDefined(GetMountedVehicle(player)) {
    AWRadioDashboardService.Refresh(n"hud-vehicle-radio");
    AWRadioDashboardService.ScheduleNativeRefresh(n"hud-vehicle-radio");
  }
  return result;
}

@wrapMethod(RadioHotkeyController)
protected cb func OnVehicleRadioCycleEvent(evt: ref<UIVehicleRadioCycleEvent>) -> Bool {
  let result = wrappedMethod(evt);
  let player = GetPlayer(GetGameInstance());
  if IsDefined(player) && IsDefined(GetMountedVehicle(player)) {
    AWRadioDashboardService.Refresh(n"hud-radio-cycle");
    AWRadioDashboardService.ScheduleNativeRefresh(n"hud-radio-cycle");
  }
  return result;
}

@wrapMethod(VehicleComponent)
protected cb func OnVehicleRadioStationInitialized(evt: ref<VehicleRadioStationInitialized>) -> Bool {
  let result = wrappedMethod(evt);
  let player = GetPlayer(GetGameInstance());
  if IsDefined(player) && IsDefined(this.GetVehicle()) && Equals(GetMountedVehicle(player), this.GetVehicle()) {
    AWRadioDashboardService.Refresh(n"native-station-initialized");
    AWRadioDashboardService.ScheduleNativeRefresh(n"native-station-initialized");
  }
  return result;
}

@wrapMethod(RadioHotkeyController)
protected cb func OnVehicleRadioStationChanged(evt: ref<VehicleRadioStationChanged>) -> Bool {
  let result = wrappedMethod(evt);
  let player = GetPlayer(GetGameInstance());
  let vehicle: wref<VehicleObject>;
  if IsDefined(player) && IsDefined(evt) {
    vehicle = GetMountedVehicle(player);
    if IsDefined(vehicle) {
      if evt.isActive && Equals(evt.radioIndex, vehicle.GetCurrentRadioIndex()) && IsNameValid(evt.radioSongName) && NotEquals(evt.radioSongName, n"None") {
        AWRadioDashboardService.NativeSongChanged(evt.radioSongName, n"hud-station-event");
      } else {
        AWRadioDashboardService.ScheduleNativeRefresh(n"hud-station-event");
      }
    }
  }
  return result;
}

@addMethod(RadioLogicController)
public func AWRadioTraceMatchesVehicle(vehicle: wref<VehicleObject>) -> Bool {
  return IsDefined(vehicle) && Equals(this.m_awDashboardVehicle, vehicle);
}
