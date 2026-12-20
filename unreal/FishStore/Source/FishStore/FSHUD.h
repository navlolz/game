#pragma once
// All 2D UI, drawn straight onto the canvas each frame (port of scripts/ui/hud.gd and phone.gd):
// main menu, top bar, prompts, notifications, help, pause / controls, the order computer, tank care,
// checkout, storage, the phone and the end-of-day report.

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "FSTypes.h"
#include "FSGame.h"
#include "FSHUD.generated.h"

class AFSStore;
class AFSTank;
class AFSRegister;
class UFont;

UCLASS()
class FISHSTORE_API AFSHUD : public AHUD
{
	GENERATED_BODY()
public:
	virtual void DrawHUD() override;

	UPROPERTY() TObjectPtr<AFSStore> Store;

	void ShowMainMenu();
	void ShowGameUI();
	void OpenComputer();
	void OpenStorage();
	void OpenReport();
	void OpenTank(AFSTank* T);
	void OpenRegister(AFSRegister* R);
	void OpenPhone(const FString& App = FString());
	bool IsReportOpen() const { return Screen == EScreen::Report; }
	void Close();

private:
	enum class EScreen : uint8 { None, Menu, Pause, Controls, Help, Computer, Tank, Register, Storage, Report, Phone };
	EScreen Screen = EScreen::Menu;
	EScreen ControlsBack = EScreen::Menu;
	void Open(EScreen S);
	void ApplyInputMode();

	// ---- immediate-mode drawing (design space is 1920 x 1080, scaled to the window)
	float S = 1.f, BaseH = 16.f, OffX = 0.f;
	FVector2D Mouse;
	bool bClick = false;
	float Wheel = 0.f;
	uint64 OpenedFrame = 0;
	UFont* Font = nullptr;
	TMap<FName, float> Scrolls;
	bool Key(const FKey& K) const;
	void Fill(float X, float Y, float W, float H, const FLinearColor& C);
	void Frame(float X, float Y, float W, float H, const FLinearColor& C, float T = 2.f);
	float Txt(const FString& T, float X, float Y, float Px = 18.f, const FLinearColor& C = FLinearColor::White);
	float TxtW(const FString& T, float Px = 18.f);
	void TxtR(const FString& T, float RightX, float Y, float Px, const FLinearColor& C);
	void TxtC(const FString& T, float CX, float Y, float Px, const FLinearColor& C);
	TArray<FString> Wrap(const FString& T, float W, float Px);
	float Para(const FString& T, float X, float Y, float W, float Px = 17.f, const FLinearColor& C = FLinearColor::White);
	bool Hover(float X, float Y, float W, float H) const;
	bool Btn(float X, float Y, float W, float H, const FString& Label, bool bEnabled = true, bool bSelected = false, float Px = 17.f);
	float Panel(const FString& Title, float W, float H, float& OutX, float& OutY, bool bCloseButton = true);
	/** Scrollable region: handles the wheel, returns the scroll offset. */
	float Scroll(FName Id, float X, float Y, float W, float H, float ContentH);
	static bool Visible(float RowY, float RowH, float Y, float H) { return RowY >= Y - 1.f && RowY + RowH <= Y + H + 1.f; }
	void Bar(float X, float Y, float W, float H, float V01, const FLinearColor& C);

	// ---- screens
	void DrawGameUI();
	void DrawMenu();
	void DrawPause();
	void DrawControls();
	void DrawHelp();
	void DrawComputer();
	void DrawTank();
	void DrawRegister();
	void DrawStorage();
	void DrawReport();
	void DrawPhone();

	// computer
	FString CompTab = TEXT("Shop");
	FString ShopSection = TEXT("Live Fish");
	FString PriceCat = TEXT("Fish");
	TArray<FFSOrderItem> Cart;
	int32 PosterSlot = 0;
	void DrawShop(float X, float Y, float W, float H, float Fee);
	void DrawPrices(float X, float Y, float W, float H);
	void DrawUpgrades(float X, float Y, float W, float H);
	void DrawExpansion(float X, float Y, float W, float H);
	void DrawStaff(float X, float Y, float W, float H);
	void DrawBills(float X, float Y, float W, float H);
	void DrawDecorate(float X, float Y, float W, float H);
	void DrawAchievements(float X, float Y, float W, float H);
	void DrawFeed(float X, float Y, float W, float H);
	void CartAdd(const FString& Type, const FString& Id);

	// panels
	TWeakObjectPtr<AFSTank> TankRef;
	TWeakObjectPtr<AFSRegister> RegRef;
	FString PhoneApp;
	FString TankCaption;
	UFSGame::FDayCosts DayCosts;
	FName Rebinding;
	bool bConfirmNew = false;
};
