module AWRadioFramework

public class AWRadioMenuPauseGuardSystem extends ScriptableSystem {
  private let m_menuListener: ref<CallbackHandle>;
  private let m_vehicleCallMenuListener: ref<CallbackHandle>;

  private func OnAttach() -> Void {
    this.m_menuListener = GameInstance
      .GetBlackboardSystem(this.GetGameInstance())
      .Get(GetAllBlackboardDefs().UI_System)
      .RegisterListenerBool(
        GetAllBlackboardDefs().UI_System.IsInMenu,
        this,
        n"OnMenuStateChanged"
      );

    this.m_vehicleCallMenuListener = GameInstance
      .GetBlackboardSystem(this.GetGameInstance())
      .Get(GetAllBlackboardDefs().UIGameData)
      .RegisterListenerBool(
        GetAllBlackboardDefs().UIGameData.Popup_VehiclesManager_IsShown,
        this,
        n"OnVehicleCallMenuStateChanged"
      );
  }

  private func OnDetach() -> Void {
    if IsDefined(this.m_vehicleCallMenuListener) {
      GameInstance
        .GetBlackboardSystem(this.GetGameInstance())
        .Get(GetAllBlackboardDefs().UIGameData)
        .UnregisterListenerBool(
          GetAllBlackboardDefs().UIGameData.Popup_VehiclesManager_IsShown,
          this.m_vehicleCallMenuListener
        );
      this.m_vehicleCallMenuListener = null;
    }

    if IsDefined(this.m_menuListener) {
      GameInstance
        .GetBlackboardSystem(this.GetGameInstance())
        .Get(GetAllBlackboardDefs().UI_System)
        .UnregisterListenerBool(
          GetAllBlackboardDefs().UI_System.IsInMenu,
          this.m_menuListener
        );

      this.m_menuListener = null;
    }
  }

  protected cb func OnVehicleCallMenuStateChanged(value: Bool) -> Bool {
    let service = AWRadioService.Get();

    if IsDefined(service) {
      service.RefreshActiveVolume(
        value ? n"call-car-menu-open" : n"call-car-menu-close"
      );
    }

    return value;
  }

  protected cb func OnMenuStateChanged(
    value: Bool
  ) -> Bool {
    let service = AWRadioService.Get();

    if !IsDefined(service) {
      return value;
    }

    service.SetGameMenuActive(
      value,
      value
        ? n"ui-menu-open"
        : n"ui-menu-close"
    );

    return value;
  }
}
