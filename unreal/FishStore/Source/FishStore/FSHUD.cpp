#include "FSHUD.h"
#include "FSStore.h"
#include "FSCatalog.h"
#include "FSMk.h"
#include "FSPlayer.h"
#include "FSTank.h"
#include "FSRegister.h"
#include "FSPeople.h"
#include "FSBox.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "GameFramework/PlayerController.h"
#include "Framework/Application/SlateApplication.h"
#include "Kismet/KismetSystemLibrary.h"

namespace
{
	const FFSCatalog& Cat() { return FFSCatalog::Get(); }
	const FLinearColor CPanel(0.035f, 0.05f, 0.075f, 0.96f);
	const FLinearColor CHead(0.45f, 0.85f, 1.f);
	const FLinearColor CDim(0.68f, 0.76f, 0.85f);
	const FLinearColor CGood(0.5f, 1.f, 0.55f);
	const FLinearColor CBad(1.f, 0.45f, 0.4f);
	const FLinearColor CWarn(1.f, 0.8f, 0.35f);
	FString M(float V) { return Mk::Money(V); }
}

// ================================================================== screen management
void AFSHUD::ShowMainMenu() { bConfirmNew = false; Open(EScreen::Menu); }
void AFSHUD::ShowGameUI() { Open(EScreen::None); }
void AFSHUD::OpenComputer() { Open(EScreen::Computer); }
void AFSHUD::OpenStorage() { Open(EScreen::Storage); }
void AFSHUD::OpenPhone(const FString& App) { PhoneApp = App; Open(EScreen::Phone); }

void AFSHUD::OpenReport()
{
	DayCosts = UFSGame::Get(this)->EndDayFinances();
	Open(EScreen::Report);
}

void AFSHUD::OpenTank(AFSTank* T)
{
	TankRef = T;
	TankCaption.Empty();
	Open(EScreen::Tank);
}

void AFSHUD::OpenRegister(AFSRegister* R)
{
	RegRef = R;
	if (R) R->bPlayerBusy = true;
	Open(EScreen::Register);
}

void AFSHUD::Close()
{
	if (Screen == EScreen::Report) return;   // the report has to be acknowledged
	if (Screen == EScreen::Menu) return;
	Open(EScreen::None);
}

void AFSHUD::Open(EScreen NewScreen)
{
	if (Screen == EScreen::Register && NewScreen != EScreen::Register && RegRef.IsValid()) RegRef->bPlayerBusy = false;
	Screen = NewScreen;
	Rebinding = NAME_None;
	OpenedFrame = GFrameCounter;
	Scrolls.Empty();
	ApplyInputMode();
}

void AFSHUD::ApplyInputMode()
{
	APlayerController* PC = GetOwningPlayerController();
	if (!PC) return;
	const bool bUI = Screen != EScreen::None;
	PC->SetShowMouseCursor(bUI);
	if (bUI)
	{
		FInputModeGameAndUI Mode;
		Mode.SetHideCursorDuringCapture(false);
		Mode.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
		PC->SetInputMode(Mode);
		int32 VX = 0, VY = 0;
		PC->GetViewportSize(VX, VY);
		PC->SetMouseLocation(VX / 2, VY / 2);
	}
	else PC->SetInputMode(FInputModeGameOnly());
	if (Store && Store->Player) Store->Player->bEnabled = !bUI;
}

// ================================================================== drawing helpers
bool AFSHUD::Key(const FKey& K) const
{
	const APlayerController* PC = GetOwningPlayerController();
	return PC && PC->WasInputKeyJustPressed(K);
}

void AFSHUD::Fill(float X, float Y, float W, float H, const FLinearColor& C) { DrawRect(C, OffX + X * S, Y * S, W * S, H * S); }

void AFSHUD::Frame(float X, float Y, float W, float H, const FLinearColor& C, float T)
{
	Fill(X, Y, W, T, C); Fill(X, Y + H - T, W, T, C);
	Fill(X, Y, T, H, C); Fill(X + W - T, Y, T, H, C);
}

float AFSHUD::Txt(const FString& T, float X, float Y, float Px, const FLinearColor& C)
{
	if (T.IsEmpty()) return Px * 1.25f;
	const float Sc = Px * S / BaseH;
	DrawText(T, FLinearColor(0, 0, 0, 0.6f * C.A), OffX + X * S + 1.f, Y * S + 1.f, Font, Sc);
	DrawText(T, C, OffX + X * S, Y * S, Font, Sc);
	return Px * 1.25f;
}

float AFSHUD::TxtW(const FString& T, float Px)
{
	float W = 0, H = 0;
	GetTextSize(T, W, H, Font, Px / BaseH);
	return W;
}

void AFSHUD::TxtR(const FString& T, float RightX, float Y, float Px, const FLinearColor& C) { Txt(T, RightX - TxtW(T, Px), Y, Px, C); }
void AFSHUD::TxtC(const FString& T, float CX, float Y, float Px, const FLinearColor& C) { Txt(T, CX - TxtW(T, Px) * 0.5f, Y, Px, C); }

TArray<FString> AFSHUD::Wrap(const FString& T, float W, float Px)
{
	TArray<FString> Out, Paras;
	T.ParseIntoArray(Paras, TEXT("\n"), false);
	for (const FString& P : Paras)
	{
		TArray<FString> Words;
		P.ParseIntoArray(Words, TEXT(" "), true);
		FString Line;
		for (const FString& Wd : Words)
		{
			const FString Try = Line.IsEmpty() ? Wd : Line + TEXT(" ") + Wd;
			if (!Line.IsEmpty() && TxtW(Try, Px) > W) { Out.Add(Line); Line = Wd; }
			else Line = Try;
		}
		Out.Add(Line);
	}
	return Out;
}

float AFSHUD::Para(const FString& T, float X, float Y, float W, float Px, const FLinearColor& C)
{
	float YY = Y;
	for (const FString& L : Wrap(T, W, Px)) YY += Txt(L, X, YY, Px, C);
	return YY - Y;
}

bool AFSHUD::Hover(float X, float Y, float W, float H) const
{
	return Mouse.X >= X && Mouse.X <= X + W && Mouse.Y >= Y && Mouse.Y <= Y + H;
}

bool AFSHUD::Btn(float X, float Y, float W, float H, const FString& Label, bool bEnabled, bool bSelected, float Px)
{
	const bool bHover = bEnabled && Hover(X, Y, W, H);
	FLinearColor C = bSelected ? FLinearColor(0.16f, 0.5f, 0.78f) : FLinearColor(0.12f, 0.2f, 0.3f);
	if (!bEnabled) C = FLinearColor(0.09f, 0.1f, 0.12f);
	else if (bHover) C = C * 1.6f;
	C.A = 0.97f;
	Fill(X, Y, W, H, C);
	Frame(X, Y, W, H, bHover ? FLinearColor(0.6f, 0.85f, 1.f) : FLinearColor(0.2f, 0.32f, 0.45f), 1.f);
	TxtC(Label, X + W * 0.5f, Y + (H - Px * 1.15f) * 0.5f, Px, bEnabled ? FLinearColor::White : FLinearColor(0.45f, 0.45f, 0.5f));
	if (bHover && bClick)
	{
		bClick = false;   // one click, one button
		return true;
	}
	return false;
}

float AFSHUD::Panel(const FString& Title, float W, float H, float& OutX, float& OutY, bool bCloseButton)
{
	const float X = (1920.f - W) * 0.5f, Y = (1080.f - H) * 0.5f;
	Fill(X, Y, W, H, CPanel);
	Frame(X, Y, W, H, FLinearColor(0.2f, 0.45f, 0.65f), 2.f);
	Fill(X, Y, W, 52, FLinearColor(0.06f, 0.12f, 0.2f, 0.98f));
	Txt(Title, X + 20, Y + 12, 24, CHead);
	if (bCloseButton && Btn(X + W - 52, Y + 8, 40, 36, TEXT("X"))) Close();
	OutX = X + 20;
	OutY = Y + 66;
	return W - 40;
}

float AFSHUD::Scroll(FName Id, float X, float Y, float W, float H, float ContentH)
{
	float& Off = Scrolls.FindOrAdd(Id);
	const float MaxOff = FMath::Max(0.f, ContentH - H);
	if (Wheel != 0.f && Hover(X, Y, W, H)) Off -= Wheel * 60.f;
	Off = FMath::Clamp(Off, 0.f, MaxOff);
	if (MaxOff > 0.f)
	{
		Fill(X + W - 5, Y, 5, H, FLinearColor(1, 1, 1, 0.06f));
		const float BH = FMath::Max(30.f, H * H / ContentH);
		Fill(X + W - 5, Y + (H - BH) * (Off / MaxOff), 5, BH, FLinearColor(0.5f, 0.75f, 1.f, 0.6f));
	}
	return Off;
}

void AFSHUD::Bar(float X, float Y, float W, float H, float V01, const FLinearColor& C)
{
	Fill(X, Y, W, H, FLinearColor(1, 1, 1, 0.1f));
	Fill(X, Y, W * FMath::Clamp(V01, 0.f, 1.f), H, C);
}

// ================================================================== frame
void AFSHUD::DrawHUD()
{
	Super::DrawHUD();
	if (!Canvas) return;
	if (!Font) Font = GEngine->GetMediumFont();
	if (BaseH <= 16.f && Font)
	{
		float W = 0, H = 0;
		GetTextSize(TEXT("Ag"), W, H, Font, 1.f);
		if (H > 1.f) BaseH = H;
	}
	// keep a 16:9 design space centered on wide screens
	S = FMath::Min(Canvas->ClipY / 1080.f, Canvas->ClipX / 1920.f);
	OffX = (Canvas->ClipX - 1920.f * S) * 0.5f;

	APlayerController* PC = GetOwningPlayerController();
	if (PC)
	{
		float MX = 0, MY = 0;
		if (PC->GetMousePosition(MX, MY)) Mouse = FVector2D((MX - OffX) / S, MY / S);
		bClick = GFrameCounter > OpenedFrame + 1 && PC->WasInputKeyJustPressed(EKeys::LeftMouseButton);
		Wheel = PC->WasInputKeyJustPressed(EKeys::MouseScrollUp) ? 1.f : (PC->WasInputKeyJustPressed(EKeys::MouseScrollDown) ? -1.f : 0.f);
	}
	UFSGame* G = UFSGame::Get(this);
	const bool bMenuKey = Key(EKeys::Escape) || Key(EKeys::Tab);   // Esc stops play-in-editor, so Tab works too

	// global keys
	if (Rebinding.IsNone() && Screen != EScreen::Menu && Screen != EScreen::Report && GFrameCounter > OpenedFrame + 1)
	{
		if (bMenuKey)
		{
			if (Screen == EScreen::None) Open(EScreen::Pause);
			else if (Screen == EScreen::Controls) Open(ControlsBack);
			else Close();
		}
		else if (Screen == EScreen::None && G && Key(G->KeyFor(TEXT("help")))) Open(EScreen::Help);
		else if (Screen == EScreen::Help && G && Key(G->KeyFor(TEXT("help")))) Close();
		else if (Screen == EScreen::None && G && Key(G->KeyFor(TEXT("phone")))) OpenPhone();
		else if (Screen == EScreen::Phone && G && Key(G->KeyFor(TEXT("phone")))) Close();
	}

	if (Screen != EScreen::Menu && Store && Store->bWorldReady) DrawGameUI();
	switch (Screen)
	{
	case EScreen::Menu: DrawMenu(); break;
	case EScreen::Pause: DrawPause(); break;
	case EScreen::Controls: DrawControls(); break;
	case EScreen::Help: DrawHelp(); break;
	case EScreen::Computer: DrawComputer(); break;
	case EScreen::Tank: DrawTank(); break;
	case EScreen::Register: DrawRegister(); break;
	case EScreen::Storage: DrawStorage(); break;
	case EScreen::Report: DrawReport(); break;
	case EScreen::Phone: DrawPhone(); break;
	default: break;
	}
}

// ================================================================== in-game overlay
void AFSHUD::DrawGameUI()
{
	UFSGame* G = UFSGame::Get(this);
	// top bar
	Fill(0, 0, 1920, 44, FLinearColor(0.02f, 0.04f, 0.07f, 0.75f));
	float X = 20;
	auto Item = [&](const FString& T, const FLinearColor& C) { Txt(T, X, 10, 20, C); X += TxtW(T, 20) + 34; };
	Item(M(G->Money), G->Money >= 0 ? CGood : CBad);
	Item(FString::Printf(TEXT("Day %d  %s"), G->Day, *UFSGame::FmtTime(G->Minutes)), FLinearColor::White);
	Item(G->bStoreOpen ? TEXT("OPEN") : TEXT("CLOSED"), G->bStoreOpen ? CGood : CBad);
	Item(FString::Printf(TEXT("Reputation %d%%"), FMath::RoundToInt(G->Reputation)), CWarn);
	Item(FString::Printf(TEXT("Level %d"), G->Level()), CHead);
	Bar(X - 26, 18, 120, 8, G->Xp / FMath::Max(1.f, G->NextLevelXp()), CHead);
	X += 110;
	Item(FString::Printf(TEXT("%s %.0f C"), *G->Wx().Name, G->Wx().Temp), FLinearColor(0.8f, 0.9f, 1));
	Item(FString::Printf(TEXT("%d followers"), G->Followers), FLinearColor(0.6f, 0.85f, 1));
	if (G->UnreadCount() > 0) Item(FString::Printf(TEXT("[%s] %d new message%s"), *G->KeyName(TEXT("phone")), G->UnreadCount(), G->UnreadCount() == 1 ? TEXT("") : TEXT("s")), CWarn);
	if (G->bPowerOut) Item(TEXT("POWER CUT"), CBad);
	if (G->bWaterOff) Item(TEXT("WATER OFF"), CBad);
	if (G->bLockedOut) Item(TEXT("LOCKED OUT"), CBad);
	TxtR(FString::Printf(TEXT("[%s] help   [Esc/Tab] menu"), *G->KeyName(TEXT("help"))), 1900, 12, 16, CDim);

	if (Screen == EScreen::None && Store->Player)
	{
		// crosshair and prompt
		Fill(959, 535, 2, 10, FLinearColor(1, 1, 1, 0.8f));
		Fill(955, 539, 10, 2, FLinearColor(1, 1, 1, 0.8f));
		const FString P = G->LocalizeKeys(Store->Player->PromptText());
		if (!P.IsEmpty())
		{
			const float W = TxtW(P, 20) + 30;
			Fill(960 - W * 0.5f, 600, W, 36, FLinearColor(0, 0, 0, 0.55f));
			TxtC(P, 960, 606, 20, FLinearColor::White);
		}
		if (AFSBox* B = Store->Player->Held)
			TxtC(G->LocalizeKeys(TEXT("Carrying: ") + B->Title() + TEXT("   [Q] drop")), 960, 1020, 18, CDim);
	}
	// notifications, newest at the bottom, fading out
	const double Now = FPlatformTime::Seconds();
	float Y = 70;
	for (const FFSNotice& N : G->Notices)
	{
		const float Age = (float)(Now - N.Time);
		if (Age > 7.f) continue;
		FLinearColor C = N.Color;
		C.A = FMath::Clamp(7.f - Age, 0.f, 1.f);
		const float W = TxtW(N.Text, 18) + 24;
		Fill(20, Y, W, 30, FLinearColor(0, 0, 0, 0.5f * C.A));
		Txt(N.Text, 32, Y + 5, 18, C);
		Y += 34;
	}
	if (G->bClosing && Screen == EScreen::None)
		TxtC(TEXT("Closing up: waiting for the last customers to leave..."), 960, 60, 20, CWarn);
}

// ================================================================== main menu, pause, controls, help
void AFSHUD::DrawMenu()
{
	UFSGame* G = UFSGame::Get(this);
	Fill(0, 0, 1920, 1080, FLinearColor(0.01f, 0.05f, 0.09f, 0.55f));
	TxtC(TEXT("Aquarium Shop Simulator"), 960, 230, 64, CHead);
	TxtC(TEXT("Run your own aquarium shop"), 960, 320, 24, CDim);
	const bool bHasSave = G->HasSave();
	float Y = 420;
	if (bConfirmNew)
	{
		TxtC(TEXT("Start over? Your saved store will be replaced when the new game saves."), 960, Y, 20, CWarn);
		if (Btn(760, Y + 50, 190, 52, TEXT("Yes, new game"))) { bConfirmNew = false; Open(EScreen::None); Store->StartGame(false); }
		if (Btn(970, Y + 50, 190, 52, TEXT("Cancel"))) bConfirmNew = false;
		return;
	}
	if (Btn(810, Y, 300, 56, TEXT("Continue"), bHasSave, false, 22)) { Open(EScreen::None); Store->StartGame(true); }
	Y += 70;
	if (Btn(810, Y, 300, 56, TEXT("New Game"), true, false, 22))
	{
		if (bHasSave) bConfirmNew = true;
		else { Open(EScreen::None); Store->StartGame(false); }
	}
	Y += 70;
	if (Btn(810, Y, 300, 56, TEXT("Controls"), true, false, 22)) { ControlsBack = EScreen::Menu; Open(EScreen::Controls); }
	Y += 70;
	if (Btn(810, Y, 300, 56, TEXT("Quit"), true, false, 22))
		UKismetSystemLibrary::QuitGame(this, GetOwningPlayerController(), EQuitPreference::Quit, false);
	TxtC(TEXT("Saves are shared with the Godot version (same file format)."), 960, 1010, 16, CDim);
}

void AFSHUD::DrawPause()
{
	float X, Y;
	Panel(TEXT("Paused"), 420, 420, X, Y);
	if (Btn(X, Y + 10, 380, 52, TEXT("Resume"))) Close();
	if (Btn(X, Y + 72, 380, 52, TEXT("Save game"))) { Store->SaveNow(); Close(); }
	if (Btn(X, Y + 134, 380, 52, TEXT("Controls"))) { ControlsBack = EScreen::Pause; Open(EScreen::Controls); }
	if (Btn(X, Y + 196, 380, 52, TEXT("Save and quit to menu"))) { Screen = EScreen::Menu; Store->QuitToMenu(); }
	if (Btn(X, Y + 258, 380, 52, TEXT("Save and quit game")))
	{
		Store->SaveNow();
		UKismetSystemLibrary::QuitGame(this, GetOwningPlayerController(), EQuitPreference::Quit, false);
	}
}

void AFSHUD::DrawControls()
{
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	const float W = Panel(TEXT("Controls"), 820, 860, X, Y, false);
	if (!Rebinding.IsNone())
	{
		// wait for any key (Esc cancels)
		TArray<FKey> All;
		EKeys::GetAllKeys(All);
		for (const FKey& K : All)
		{
			if (K.IsAxis1D() || K.IsAxis2D() || K.IsAxis3D() || K.IsTouch() || K.IsGamepadKey() || K == EKeys::MouseScrollUp || K == EKeys::MouseScrollDown) continue;
			if (!Key(K)) continue;
			if (K != EKeys::Escape && K != EKeys::LeftMouseButton) G->Rebind(Rebinding, K);
			Rebinding = NAME_None;
			OpenedFrame = GFrameCounter;
			break;
		}
	}
	for (int32 I = 0; I < G->Binds.Num(); ++I)
	{
		const UFSGame::FBind& B = G->Binds[I];
		const float RY = Y + I * 46;
		Txt(B.Label, X, RY + 8, 18);
		const bool bWaiting = Rebinding == B.Action;
		if (Btn(X + 380, RY, 240, 40, bWaiting ? TEXT("Press a key...") : B.Key.GetDisplayName().ToString(), true, bWaiting) && Rebinding.IsNone())
			Rebinding = B.Action;
	}
	const float BY = Y + G->Binds.Num() * 46 + 10;
	Txt(FString::Printf(TEXT("Mouse sensitivity: %.2f"), G->MouseSens), X, BY + 8, 18);
	if (Btn(X + 380, BY, 60, 40, TEXT("-"))) G->MouseSens = FMath::Max(0.1f, G->MouseSens - 0.1f);
	if (Btn(X + 450, BY, 60, 40, TEXT("+"))) G->MouseSens = FMath::Min(4.f, G->MouseSens + 0.1f);
	if (Btn(X, BY + 60, 240, 46, TEXT("Reset to defaults"))) G->ResetKeybinds();
	if (Btn(X + W - 240, BY + 60, 240, 46, TEXT("Done"))) Open(ControlsBack);
}

void AFSHUD::DrawHelp()
{
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	const float W = Panel(TEXT("How to run your fish store"), 1200, 900, X, Y);
	const FString T = G->LocalizeKeys(TEXT(
		"Controls: WASD move, Shift sprint, [C] crouch (Ctrl hold), Space jump, mouse look, [E] / left click interact, [F] / right click secondary, "
		"[Q] drop box, [R] pack up a shelf (stock gets boxed) or an empty tank, [P] phone, [H] help, Esc or Tab menu.\n\n"
		"1. Order stock at the computer in the back room. A delivery truck drops boxes in the back room soon after.\n"
		"2. Stock shelves: pick up a product box and press [E] on a shelf slot to put items out. Customers buy what's on the shelves. [F] takes one back.\n"
		"3. Live fish: carry a fish box to a tank and press [E] to release one fish ([F] releases all). Saltwater fish need a saltwater tank, sharks need the 300 gal Shark Tank. Corals need a reef light or they bleach.\n"
		"4. Decorate: carry plants or decorations to a tank and press [E]. Fish hide inside skulls, castles, caves and logs.\n"
		"5. Equipment: use filters, LED lights, heaters, air pumps, gravel, medicine and more directly on a tank ([E] while carrying the box).\n"
		"6. Tank care: look at a tank and press [E]. Feed fish, scrub algae, change water, give medicine, remove dead fish. Dirty tanks make fish sick, and sick fish die without medicine!\n"
		"7. Open the store: flip the sign by the front door. Check customers out at the register (scan items, then charge the card or count out the change).\n"
		"8. Night: from 5 PM, turn the sign to CLOSED to end the day (it closes by itself at midnight). You get a report of earnings. Bills (electricity, water, rent) arrive every 3 days. Pay them on the computer or face late fees, power cuts and lock-outs!\n"
		"9. Grow: buy more tanks and shelves (Furniture in the shop), then place them on the green markers. Buy upgrades, licenses, store expansions, and hire staff from the computer.\n\n"
		"Unused stock can go in the storage rack (back room). Stockers carry delivery boxes to storage and refill shelves from it, and aquarists use medicine from storage. "
		"With empty hands, [E] / [F] on a shelf slot takes one / all of its items out."));
	Para(T, X, Y, W, 19);
}

// ================================================================== computer
void AFSHUD::DrawComputer()
{
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	const float W = Panel(FString::Printf(TEXT("Store Computer  -  %s"), *G->StoreName), 1780, 1000, X, Y);
	static const TCHAR* Tabs[] = {TEXT("Shop"), TEXT("Prices"), TEXT("Upgrades"), TEXT("Expansion"), TEXT("Staff"), TEXT("Bills"), TEXT("Decorate"), TEXT("Achievements"), TEXT("FinFeed")};
	float TX = X;
	for (const TCHAR* T : Tabs)
	{
		FString Label = T;
		if (Label == TEXT("Bills"))
		{
			int32 Due = 0;
			for (int32 I : G->UnpaidBills()) if (G->Day >= G->Bills[I].Due) ++Due;
			if (Due > 0) Label += FString::Printf(TEXT(" (%d!)"), Due);
		}
		const float BW = TxtW(Label, 18) + 34;
		if (Btn(TX, Y, BW, 42, Label, true, CompTab == T, 18)) { CompTab = T; Scrolls.Empty(); }
		TX += BW + 8;
	}
	TxtR(FString::Printf(TEXT("Money: %s"), *M(G->Money)), X + W, Y + 10, 20, CGood);
	const float CY = Y + 60, CH = 1000 - 66 - 60 - 20;
	if (CompTab == TEXT("Shop")) DrawShop(X, CY, W, CH, 0.f);
	else if (CompTab == TEXT("Prices")) DrawPrices(X, CY, W, CH);
	else if (CompTab == TEXT("Upgrades")) DrawUpgrades(X, CY, W, CH);
	else if (CompTab == TEXT("Expansion")) DrawExpansion(X, CY, W, CH);
	else if (CompTab == TEXT("Staff")) DrawStaff(X, CY, W, CH);
	else if (CompTab == TEXT("Bills")) DrawBills(X, CY, W, CH);
	else if (CompTab == TEXT("Decorate")) DrawDecorate(X, CY, W, CH);
	else if (CompTab == TEXT("Achievements")) DrawAchievements(X, CY, W, CH);
	else DrawFeed(X, CY, W, CH);
}

void AFSHUD::CartAdd(const FString& Type, const FString& Id)
{
	for (FFSOrderItem& C : Cart) if (C.Type == Type && C.Id == Id) { C.Count++; return; }
	Cart.Add({Type, Id, 1});
}

void AFSHUD::DrawShop(float X, float Y, float W, float H, float Fee)
{
	UFSGame* G = UFSGame::Get(this);
	TArray<FString> Sections = {TEXT("Live Fish"), TEXT("Saltwater Fish"), TEXT("Furniture")};
	Sections.Append(Cat().Categories);
	const bool bNarrow = W < 900.f;   // phone
	float SideW = bNarrow ? 0.f : 200.f;
	if (bNarrow)
	{
		// section picker as a row of small buttons
		float SX = X, SY = Y;
		for (const FString& Sec : Sections)
		{
			const float BW = TxtW(Sec, 14) + 18;
			if (SX + BW > X + W) { SX = X; SY += 34; }
			if (Btn(SX, SY, BW, 30, Sec, true, ShopSection == Sec, 14)) { ShopSection = Sec; Scrolls.Remove(TEXT("shop")); }
			SX += BW + 4;
		}
		H -= SY + 40 - Y;
		Y = SY + 40;
	}
	else
		for (int32 I = 0; I < Sections.Num(); ++I)
			if (Btn(X, Y + I * 44, SideW - 10, 38, Sections[I], true, ShopSection == Sections[I], 16)) { ShopSection = Sections[I]; Scrolls.Remove(TEXT("shop")); }
	// entries
	struct FEntry { FString Type, Id; };
	TArray<FEntry> Es;
	if (ShopSection == TEXT("Live Fish") || ShopSection == TEXT("Saltwater Fish"))
	{
		const bool bSalt = ShopSection == TEXT("Saltwater Fish");
		for (const FString& K : Cat().FishOrder) if ((Cat().Fish[K].Water == TEXT("salt")) == bSalt) Es.Add({TEXT("fish"), K});
	}
	else if (ShopSection == TEXT("Furniture")) for (const FString& K : Cat().FixtureOrder) Es.Add({TEXT("fixture"), K});
	else for (const FString& K : Cat().ProductOrder) if (Cat().Products[K].Cat == ShopSection) Es.Add({TEXT("product"), K});

	const float CartW = bNarrow ? 0.f : 380.f;
	const float LX = X + SideW, LW = W - SideW - CartW - (bNarrow ? 0.f : 20.f);
	const float ListH = bNarrow ? H - 190.f : H;
	const float RH = 66;
	const float Off = Scroll(TEXT("shop"), LX, Y, LW, ListH, Es.Num() * RH);
	for (int32 I = 0; I < Es.Num(); ++I)
	{
		const float RY = Y + I * RH - Off;
		if (!Visible(RY, RH - 6, Y, ListH)) continue;
		const FEntry& E = Es[I];
		FString Lic, Details;
		if (E.Type == TEXT("product"))
		{
			const FFSProduct& P = Cat().Products[E.Id];
			Lic = P.Lic;
			Details = FString::Printf(TEXT("%d per box  |  sells for %s"), P.Box, *M(P.Price));
		}
		else if (E.Type == TEXT("fish"))
		{
			const FFSFish& F = Cat().Fish[E.Id];
			Lic = F.Lic;
			Details = FString::Printf(TEXT("%d fish per bag  |  sells for %s each"), F.Batch, *M(F.Price));
		}
		else
		{
			Lic = Cat().Fixtures[E.Id].Lic;
			Details = TEXT("furniture");
		}
		const bool bUnlocked = G->IsUnlocked(Lic);
		if (!bUnlocked) Details = TEXT("Needs the ") + (Cat().Licenses.Contains(Lic) ? Cat().Licenses[Lic].Name : Lic);
		const float Deal = G->DealFor(E.Type, E.Id);
		if (bUnlocked && Deal > 0.f) Details += FString::Printf(TEXT("  |  %d%% OFF TODAY"), FMath::RoundToInt(Deal * 100));
		Fill(LX, RY, LW - 10, RH - 6, bUnlocked ? FLinearColor(0.08f, 0.12f, 0.17f, 0.95f) : FLinearColor(0.06f, 0.07f, 0.09f, 0.95f));
		Txt(Cat().ItemName(E.Id), LX + 12, RY + 6, 18, bUnlocked ? FLinearColor::White : FLinearColor(0.55f, 0.55f, 0.6f));
		Txt(Details, LX + 12, RY + 32, 14, bUnlocked ? CDim : FLinearColor(1, 0.6f, 0.45f));
		TxtR(M(G->UnitOrderCost(E.Type, E.Id)), LX + LW - 120, RY + 18, 20, bUnlocked ? CGood : FLinearColor(0.5f, 0.5f, 0.55f));
		if (Btn(LX + LW - 104, RY + 12, 84, 36, TEXT("Add"), bUnlocked)) CartAdd(E.Type, E.Id);
	}
	// cart
	const float CX = bNarrow ? X : X + W - CartW;
	float CY = bNarrow ? Y + ListH + 8 : Y;
	const float CW = bNarrow ? W : CartW;
	if (!bNarrow) { Txt(TEXT("Shopping Cart"), CX, CY, 22, CHead); CY += 36; }
	const float CartH = bNarrow ? 90.f : H - 230.f;
	const float COff = Scroll(TEXT("cart"), CX, CY, CW, CartH, Cart.Num() * 40.f);
	for (int32 I = 0; I < Cart.Num(); ++I)
	{
		const float RY = CY + I * 40 - COff;
		if (!Visible(RY, 34, CY, CartH)) continue;
		Txt(FString::Printf(TEXT("%dx %s"), Cart[I].Count, *Cat().ItemName(Cart[I].Id)), CX, RY + 6, 15);
		if (Btn(CX + CW - 86, RY, 38, 32, TEXT("-"))) { if (--Cart[I].Count <= 0) { Cart.RemoveAt(I); break; } }
		if (Btn(CX + CW - 44, RY, 38, 32, TEXT("+"))) Cart[I].Count++;
	}
	CY += CartH + 8;
	const float Total = G->OrderCost(Cart) * (1.f + Fee);
	Txt(FString::Printf(TEXT("Total: %s%s"), *M(Total), Fee > 0 ? *FString::Printf(TEXT(" (incl. %d%% app fee)"), FMath::RoundToInt(Fee * 100)) : TEXT("")),
		CX, CY, 18, G->CanAfford(Total) ? FLinearColor::White : CBad);
	if (!bNarrow)
	{
		Txt(FString::Printf(TEXT("Truck arrives ~%d game minutes after ordering"), FMath::RoundToInt(G->DeliveryMinutes())), CX, CY + 28, 14, CDim);
		CY += 56;
	}
	else CY += 26;
	if (Btn(CX, CY, CW * 0.62f, 44, TEXT("Place Order"), Cart.Num() > 0 && G->CanAfford(Total)))
		if (G->PlaceOrder(Cart, Fee)) Cart.Empty();
	if (Btn(CX + CW * 0.65f, CY, CW * 0.35f, 44, TEXT("Clear"), Cart.Num() > 0)) Cart.Empty();
}

void AFSHUD::DrawPrices(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	TArray<FString> Cats = {TEXT("Fish")};
	Cats.Append(Cat().Categories);
	float BX = X;
	for (const FString& C : Cats)
	{
		const float BW = TxtW(C, 16) + 26;
		if (Btn(BX, Y, BW, 36, C, true, PriceCat == C, 16)) { PriceCat = C; Scrolls.Remove(TEXT("prices")); }
		BX += BW + 6;
	}
	TArray<FString> Ids;
	if (PriceCat == TEXT("Fish")) { for (const FString& K : Cat().FishOrder) if (G->IsUnlocked(Cat().Fish[K].Lic)) Ids.Add(K); }
	else for (const FString& K : Cat().ProductOrder) if (Cat().Products[K].Cat == PriceCat && G->IsUnlocked(Cat().Products[K].Lic)) Ids.Add(K);
	Txt(TEXT("Customers compare your price to the market price. Up to ~10-40% above market is usually OK."), X, Y + 48, 16, CDim);
	if (Btn(X, Y + 78, 200, 36, TEXT("Set all to market"))) for (const FString& I : Ids) G->SetPrice(I, Cat().MarketPrice(I));
	if (Btn(X + 210, Y + 78, 120, 36, TEXT("All +10%"))) for (const FString& I : Ids) G->SetPrice(I, G->GetPrice(I) * 1.1f);
	if (Btn(X + 340, Y + 78, 120, 36, TEXT("All -10%"))) for (const FString& I : Ids) G->SetPrice(I, G->GetPrice(I) * 0.9f);
	const float HY = Y + 128;
	Txt(TEXT("Item"), X, HY, 15, CDim); Txt(TEXT("Your cost"), X + 420, HY, 15, CDim); Txt(TEXT("Market"), X + 540, HY, 15, CDim);
	Txt(TEXT("Your price"), X + 660, HY, 15, CDim); Txt(TEXT("Profit"), X + 1080, HY, 15, CDim);
	const float LY = HY + 30, LH = H - (LY - Y), RH = 44;
	const float Off = Scroll(TEXT("prices"), X, LY, W, LH, Ids.Num() * RH);
	for (int32 I = 0; I < Ids.Num(); ++I)
	{
		const float RY = LY + I * RH - Off;
		if (!Visible(RY, RH - 4, LY, LH)) continue;
		const FString& Id = Ids[I];
		const float Unit = Cat().Fish.Contains(Id) ? Cat().Fish[Id].Cost : Cat().Products[Id].Cost;
		const float Mkt = Cat().MarketPrice(Id), P = G->GetPrice(Id);
		Txt(Cat().ItemName(Id), X, RY + 8, 17);
		Txt(M(Unit), X + 420, RY + 8, 17);
		Txt(M(Mkt), X + 540, RY + 8, 17);
		if (Btn(X + 660, RY, 50, 36, TEXT("-1"))) G->SetPrice(Id, FMath::Max(0.01f, P - 1.f));
		if (Btn(X + 714, RY, 60, 36, TEXT("-.10"))) G->SetPrice(Id, FMath::Max(0.01f, P - 0.1f));
		TxtC(M(P), X + 840, RY + 8, 18, FLinearColor::White);
		if (Btn(X + 906, RY, 60, 36, TEXT("+.10"))) G->SetPrice(Id, P + 0.1f);
		if (Btn(X + 970, RY, 50, 36, TEXT("+1"))) G->SetPrice(Id, P + 1.f);
		Txt(FString::Printf(TEXT("%s  (%d%% of market)"), *M(P - Unit), FMath::RoundToInt(P / FMath::Max(0.01f, Mkt) * 100.f)), X + 1080, RY + 8, 16,
			P <= Mkt * 1.25f ? CGood : CWarn);
	}
}

void AFSHUD::DrawUpgrades(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	const float RH = 58;
	const int32 N = Cat().LicenseOrder.Num() + Cat().UpgradeOrder.Num() + 2;
	const float Off = Scroll(TEXT("upg"), X, Y, W, H, N * RH + 40);
	float RY = Y - Off;
	auto Row = [&](const FString& Name, const FString& Desc, const FString& BtnText, bool bEnabled) -> bool {
		bool bRes = false;
		if (Visible(RY, RH - 6, Y, H))
		{
			Fill(X, RY, W - 12, RH - 6, FLinearColor(0.08f, 0.12f, 0.17f, 0.9f));
			Txt(Name, X + 10, RY + 14, 18);
			Para(Desc, X + 360, RY + 6, W - 600, 14, CDim);
			bRes = Btn(X + W - 220, RY + 8, 200, 36, BtnText, bEnabled);
		}
		RY += RH;
		return bRes;
	};
	auto Head = [&](const FString& T) { if (Visible(RY, 30, Y, H)) Txt(T, X, RY + 14, 20, CWarn); RY += RH; };
	Head(FString::Printf(TEXT("Store level %d   -   LICENSES (unlock new fish & products)"), G->Level()));
	for (const FString& Id : Cat().LicenseOrder)
	{
		const FFSLicense& L = Cat().Licenses[Id];
		const bool bOwned = G->Licenses.Contains(Id);
		const FString Lv = G->Level() >= L.Level ? FString() : FString::Printf(TEXT("  (requires level %d)"), L.Level);
		if (Row(L.Name, L.Desc + Lv, bOwned ? TEXT("Owned") : TEXT("Buy ") + M(L.Cost), !bOwned && G->Level() >= L.Level && G->CanAfford(L.Cost)))
			G->BuyLicense(Id);
	}
	Head(TEXT("UPGRADES"));
	for (const FString& Id : Cat().UpgradeOrder)
	{
		const FFSUpgrade& U = Cat().Upgrades[Id];
		const int32 Lvl = G->UpgradeLevel(Id);
		const bool bMax = Lvl >= U.Max;
		const float Cost = G->UpgradeCost(Id);
		const FString Name = U.Max > 1 ? FString::Printf(TEXT("%s  (%d/%d)"), *U.Name, Lvl, U.Max) : U.Name;
		const FString Lv = G->Level() >= U.Level ? FString() : FString::Printf(TEXT("  (requires level %d)"), U.Level);
		if (Row(Name, U.Desc + Lv, bMax ? TEXT("Maxed") : TEXT("Buy ") + M(Cost), !bMax && G->Level() >= U.Level && G->CanAfford(Cost)))
			G->BuyUpgrade(Id);
	}
}

void AFSHUD::DrawExpansion(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	Txt(FString::Printf(TEXT("Current store size: %d sections (%d furniture spots)"), 2 + G->Expansion, Cat().GetSlots(G->Expansion).Num()), X, Y, 20);
	float RY = Y + 50;
	for (int32 I = 0; I < Cat().Expansions.Num(); ++I)
	{
		const FFSExpansion& E = Cat().Expansions[I];
		const bool bDone = I < G->Expansion, bNext = I == G->Expansion;
		Txt(FString::Printf(TEXT("%s - %s (requires level %d) - adds 6 furniture spots"), *E.Name, *M(E.Cost), E.Level), X, RY + 8, 18,
			bDone ? CGood : (bNext ? FLinearColor::White : FLinearColor(0.6f, 0.6f, 0.6f)));
		if (bDone) Txt(TEXT("BUILT"), X + 900, RY + 8, 18, CGood);
		else if (bNext && Btn(X + 900, RY, 160, 38, TEXT("Expand!"), G->Level() >= E.Level && G->CanAfford(E.Cost))) G->BuyExpansion();
		RY += 50;
	}
	Txt(TEXT("Expansions knock out the east wall and add floor space. Rent goes up with each expansion."), X, RY + 20, 16, CDim);
}

void AFSHUD::DrawStaff(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	Txt(TEXT("Staff are paid their daily wage at closing."), X, Y, 18);
	float RY = Y + 40;
	for (const FString& Id : Cat().StaffOrder)
	{
		const FFSStaff& St = Cat().Staff[Id];
		const bool bLocked = G->Xp < St.Unlock, bFull = G->StaffCount(Id) >= St.Max;
		Fill(X, RY, W - 12, 64, FLinearColor(0.08f, 0.12f, 0.17f, 0.9f));
		Txt(FString::Printf(TEXT("%s (%d/%d)"), *St.Name, G->StaffCount(Id), St.Max), X + 10, RY + 20, 18);
		Para(St.Desc + (bLocked ? FString::Printf(TEXT("  [Unlocks at %s lifetime earnings]"), *M(St.Unlock)) : FString()), X + 280, RY + 6, W - 560, 15, CDim);
		if (Btn(X + W - 250, RY + 12, 230, 40, FString::Printf(TEXT("Hire (%s/day)"), *M(St.Wage)), !bLocked && !bFull)) G->Hire(Id);
		RY += 72;
	}
	Txt(TEXT("Your staff:"), X, RY + 14, 20, CHead);
	RY += 50;
	if (G->Employees.Num() == 0) Txt(TEXT("Nobody yet."), X, RY, 16, CDim);
	for (int32 I = 0; I < G->Employees.Num(); ++I)
	{
		const FFSEmployee& E = G->Employees[I];
		const FFSStaff* St = Cat().Staff.Find(E.Type);
		Txt(FString::Printf(TEXT("%s - %s"), *E.Name, St ? *St->Name : *E.Type), X, RY + 8, 18);
		if (Btn(X + 420, RY, 100, 36, TEXT("Fire"))) { G->Fire(I); break; }
		RY += 44;
	}
}

void AFSHUD::DrawBills(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	float RY = Y + Para(FString::Printf(TEXT("Bills are issued every %d days and are due %d days later. Late bills get fees; very late ones cut your power/water or lock the store."),
		UFSGame::BILL_PERIOD, UFSGame::BILL_PERIOD), X, Y, W, 16, CDim) + 16;
	const TArray<int32> Un = G->UnpaidBills();
	if (Un.Num() == 0) { Txt(TEXT("No unpaid bills."), X, RY, 18, CGood); RY += 40; }
	for (int32 I : Un)
	{
		const FFSBill& B = G->Bills[I];
		const bool bLate = G->Day > B.Due;
		Txt(FString::Printf(TEXT("%s bill: %s  (issued day %d, due day %d)%s"), *B.Kind, *M(B.Amount), B.Issued, B.Due, bLate ? TEXT("  OVERDUE!") : TEXT("")),
			X, RY + 8, 18, bLate ? CBad : FLinearColor::White);
		if (Btn(X + 820, RY, 110, 38, TEXT("Pay"), G->CanAfford(B.Amount))) { G->PayBill(I); break; }
		RY += 46;
	}
	RY += 20;
	Txt(TEXT("Accrued since last bill (estimate):"), X, RY, 18, CHead);
	RY += 32;
	for (const auto& A : G->Accrued) { Txt(FString::Printf(TEXT("  %s: %s"), *A.Key, *M(A.Value)), X, RY, 17); RY += 26; }
}

void AFSHUD::DrawDecorate(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	const float ColW = (W - 40) / 4.f;
	auto Column = [&](int32 Col, const FString& Title, const FString& Kind, const TArray<FString>& Order, TFunctionRef<FString(const FString&)> NameOf,
		TFunctionRef<float(const FString&)> CostOf, TFunctionRef<FLinearColor(const FString&)> ColorOf, const FString& Current) {
		const float CX = X + Col * (ColW + 13);
		Txt(Title, CX, Y, 20, CHead);
		const float LY = Y + 36, LH = H - 36, RH = 46;
		const float Off = Scroll(FName(*Kind), CX, LY, ColW, LH, Order.Num() * RH);
		for (int32 I = 0; I < Order.Num(); ++I)
		{
			const float RY = LY + I * RH - Off;
			if (!Visible(RY, RH - 6, LY, LH)) continue;
			const FString& Id = Order[I];
			Fill(CX, RY + 4, 30, 30, ColorOf(Id));
			const bool bOwned = G->DecorOwns(Kind, Id);
			const bool bCur = Current == Id;
			const FString Label = bCur ? TEXT("In use") : (bOwned ? TEXT("Use") : M(CostOf(Id)));
			Txt(NameOf(Id), CX + 40, RY + 10, 16);
			if (Btn(CX + ColW - 110, RY + 2, 100, 36, Label, !bCur && (bOwned || G->CanAfford(CostOf(Id))), bCur, 15))
				G->SetDecor(Kind, Id, PosterSlot);
		}
	};
	Column(0, TEXT("Wall paint"), TEXT("wall"), Cat().WallOrder,
		[](const FString& I) { return Cat().WallPaints[I].Name; }, [](const FString& I) { return Cat().WallPaints[I].Cost; },
		[](const FString& I) { return Cat().WallPaints[I].Color; }, G->DecorWall);
	Column(1, TEXT("Trim & awnings"), TEXT("trim"), Cat().TrimOrder,
		[](const FString& I) { return Cat().Trims[I].Name; }, [](const FString& I) { return Cat().Trims[I].Cost; },
		[](const FString& I) { return Cat().Trims[I].Color; }, G->DecorTrim);
	Column(2, TEXT("Floor"), TEXT("floor"), Cat().FloorOrder,
		[](const FString& I) { return Cat().Floors[I].Name; }, [](const FString& I) { return Cat().Floors[I].Cost; },
		[](const FString& I) { return Cat().Floors[I].A; }, G->DecorFloor);
	// posters: pick a wall spot, then a poster
	const float PX = X + 3 * (ColW + 13);
	Txt(TEXT("Posters"), PX, Y, 20, CHead);
	Txt(TEXT("Wall spot:"), PX, Y + 38, 15, CDim);
	for (int32 I = 0; I < 10; ++I)
	{
		const bool bUsed = G->DecorPosters.Contains(I);
		if (Btn(PX + 90 + (I % 5) * 50, Y + 32 + (I / 5) * 40, 44, 34, FString::FromInt(I + 1) + (bUsed ? TEXT("*") : TEXT("")), true, PosterSlot == I, 14)) PosterSlot = I;
	}
	const FString* Cur = G->DecorPosters.Find(PosterSlot);
	if (Btn(PX, Y + 118, ColW - 10, 34, TEXT("Take poster down"), Cur != nullptr, false, 15)) G->SetDecor(TEXT("poster"), FString(), PosterSlot);
	const float LY = Y + 162, LH = H - 162, RH = 46;
	const float Off = Scroll(TEXT("poster"), PX, LY, ColW, LH, Cat().PosterOrder.Num() * RH);
	for (int32 I = 0; I < Cat().PosterOrder.Num(); ++I)
	{
		const float RY = LY + I * RH - Off;
		if (!Visible(RY, RH - 6, LY, LH)) continue;
		const FString& Id = Cat().PosterOrder[I];
		const FFSPoster& P = Cat().Posters[Id];
		Fill(PX, RY + 4, 22, 30, P.Bg1);
		Fill(PX + 5, RY + 14, 12, 8, P.Fish);
		const bool bOwned = G->DecorOwns(TEXT("poster"), Id);
		const bool bHere = Cur && *Cur == Id;
		Txt(P.Name, PX + 32, RY + 10, 16);
		if (Btn(PX + ColW - 110, RY + 2, 100, 36, bHere ? TEXT("Here") : (bOwned ? TEXT("Hang") : M(P.Cost)), !bHere && (bOwned || G->CanAfford(P.Cost)), bHere, 15))
			G->SetDecor(TEXT("poster"), Id, PosterSlot);
	}
}

void AFSHUD::DrawAchievements(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	const TArray<FFSAchievement>& As = Cat().Achievements;
	Txt(FString::Printf(TEXT("Unlocked %d / %d"), G->AchievementsDone.Num(), As.Num()), X, Y, 20, CHead);
	const float LY = Y + 40, LH = H - 40, RH = 58;
	const float Off = Scroll(TEXT("ach"), X, LY, W, LH, As.Num() * RH);
	for (int32 I = 0; I < As.Num(); ++I)
	{
		const float RY = LY + I * RH - Off;
		if (!Visible(RY, RH - 6, LY, LH)) continue;
		const FFSAchievement& A = As[I];
		const int32* Done = G->AchievementsDone.Find(A.Id);
		Fill(X, RY, W - 12, RH - 6, Done ? FLinearColor(0.1f, 0.2f, 0.12f, 0.9f) : FLinearColor(0.08f, 0.1f, 0.14f, 0.9f));
		Txt(A.Name, X + 12, RY + 4, 18, Done ? CWarn : FLinearColor::White);
		Txt(A.Desc, X + 12, RY + 28, 14, CDim);
		if (Done) TxtR(FString::Printf(TEXT("Unlocked on day %d  (+%s)"), *Done, *M(A.Reward)), X + W - 30, RY + 16, 16, CGood);
		else
		{
			const float V = G->Stats.FindRef(A.Stat);
			Bar(X + W - 420, RY + 22, 240, 10, V / FMath::Max(1.f, A.Goal), CHead);
			TxtR(FString::Printf(TEXT("%d / %d"), (int32)FMath::Min(V, A.Goal), (int32)A.Goal), X + W - 30, RY + 16, 16, CDim);
		}
	}
}

void AFSHUD::DrawFeed(float X, float Y, float W, float H)
{
	UFSGame* G = UFSGame::Get(this);
	const float Avg = Store->AverageRating();
	Txt(FString::Printf(TEXT("@%s   %d followers   %s (%d reviews)"), *G->StoreName.Replace(TEXT(" "), TEXT("")).ToLower(), G->Followers,
		Store->ReviewCount() > 0 ? *FString::Printf(TEXT("%.1f stars"), Avg) : TEXT("no reviews yet"), Store->ReviewCount()), X, Y, W < 900 ? 16 : 20, CHead);
	const float LY = Y + 40, LH = H - 40, TW = W - 40;
	// variable-height cards: measure first
	TArray<float> Hs;
	float Total = 0;
	for (const FFSPost& P : G->Posts) { const float CH = 74 + Wrap(P.Text, TW - 20, 16).Num() * 20.f; Hs.Add(CH); Total += CH + 8; }
	const float Off = Scroll(TEXT("feed"), X, LY, W, LH, Total);
	if (G->Posts.Num() == 0) Para(TEXT("Nothing yet. Customers post reviews after they shop, and you can post photos of your tanks from the tank care screen."), X, LY, W - 20, 16, CDim);
	float RY = LY - Off;
	for (int32 I = 0; I < G->Posts.Num(); ++I)
	{
		const FFSPost& P = G->Posts[I];
		if (Visible(RY, Hs[I], LY, LH))
		{
			Fill(X, RY, TW, Hs[I], P.bOwn ? FLinearColor(0.06f, 0.13f, 0.2f, 0.95f) : FLinearColor(0.08f, 0.1f, 0.14f, 0.95f));
			Fill(X + 10, RY + 10, 30, 30, FSHexColor(P.Color.IsEmpty() ? TEXT("4db6ac") : P.Color));
			Txt(TEXT("@") + P.User, X + 50, RY + 8, 17, P.bOwn ? CHead : FLinearColor::White);
			Txt(FString::Printf(TEXT("Day %d %s"), P.Day, *UFSGame::FmtTime(P.Min)), X + 50, RY + 30, 13, CDim);
			if (!P.bOwn)
			{
				FString Stars;
				for (int32 K = 0; K < 5; ++K) Stars += K < P.Stars ? TEXT("*") : TEXT("-");
				TxtR(Stars, X + TW - 14, RY + 8, 22, CWarn);
			}
			Para(P.Text, X + 10, RY + 50, TW - 20, 16);
			if (Btn(X + TW - 150, RY + Hs[I] - 40, 136, 32, FString::Printf(TEXT("%s %d"), P.bLiked ? TEXT("Liked") : TEXT("Like"), P.Likes), !P.bOwn, P.bLiked, 14))
				Store->ToggleLike(I);
		}
		RY += Hs[I] + 8;
	}
}

// ================================================================== tank care
void AFSHUD::DrawTank()
{
	AFSTank* T = TankRef.Get();
	if (!T) { Close(); return; }
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	Panel(T->Spec ? T->Spec->Name : TEXT("Tank"), 1300, 860, X, Y);
	const FFSTankData& TD = T->TD();
	float RY = Y;
	auto StatBar = [&](const FString& L, float V, bool bGoodHigh) {
		Txt(L, X, RY, 17);
		const float F = FMath::Clamp(V / 100.f, 0.f, 1.f);
		const float Good = bGoodHigh ? F : 1.f - F;
		Bar(X + 170, RY + 6, 300, 12, F, Good > 0.6f ? CGood : (Good > 0.3f ? CWarn : CBad));
		Txt(FString::Printf(TEXT("%d%%"), FMath::RoundToInt(V)), X + 485, RY, 16, CDim);
		RY += 26;
	};
	StatBar(TEXT("Water quality"), T->Quality(), true);
	StatBar(TEXT("Algae"), TD.Algae, false);
	StatBar(TEXT("Waste / dirt"), TD.Dirt, false);
	StatBar(TEXT("Avg hunger"), T->AvgHunger(), false);
	const float TW = 820;
	auto Line = [&](const FString& S, const FLinearColor& C = FLinearColor::White) { RY += Para(S, X, RY, TW, 16, C); };
	Line(FString::Printf(TEXT("Stocking: %.1f / %d   Water: %s"), T->Bioload(), T->Spec ? T->Spec->Cap : 0, T->IsSalt() ? TEXT("Saltwater") : TEXT("Freshwater")));
	Line(FString::Printf(TEXT("Filter tier %d  |  Light: %s  |  Heater: %s  |  Air pump: %s  |  CO2: %s"), TD.Filter, *Cat().Light(TD.Light).Name,
		TD.bHeater ? TEXT("yes") : TEXT("NO"), TD.bAir ? TEXT("yes") : TEXT("no"), TD.bCO2 ? TEXT("yes") : TEXT("no")));
	FString Sub = TEXT("Substrate: ") + Cat().ItemName(TD.Substrate);
	if (TD.Medicated > 0) Sub += FString::Printf(TEXT("   Medicated (%dh left)"), (int32)TD.Medicated);
	if (TD.Fert > 0) Sub += TEXT("   Fertilized");
	Line(Sub);
	if (T->IsSalt())
	{
		const bool bReef = Cat().ReefLights.Contains(TD.Light);
		Line(FString::Printf(TEXT("Protein skimmer: %s  |  Wavemaker: %s  |  Reef light: %s"), TD.bSkimmer ? TEXT("yes") : TEXT("no"), TD.bWave ? TEXT("yes") : TEXT("no"),
			bReef ? TEXT("yes") : TEXT("NO - corals will bleach")), bReef ? FLinearColor::White : CBad);
		if (T->CoralCount() > 0)
		{
			float Worst = 0;
			for (const FFSPlantData& P : TD.Plants) if (const FFSPlant* PD = Cat().Plants.Find(P.Id)) if (PD->Kind == TEXT("coral")) Worst = FMath::Max(Worst, P.Bleach);
			Line(FString::Printf(TEXT("Corals: %d  |  Health: %s%s%s"), T->CoralCount(), Worst < 25 ? TEXT("colorful") : (Worst < 60 ? TEXT("fading") : TEXT("BLEACHING")),
				TD.Supp > 0 ? TEXT("   Supplemented") : TEXT(""), TD.CoralFed > 0 ? TEXT("   Coral-fed") : TEXT("")), Worst < 25 ? CGood : (Worst < 60 ? CWarn : CBad));
		}
	}
	RY += 10;
	Txt(TEXT("Fish"), X, RY, 19, CHead);
	RY += 28;
	struct FGrp { int32 N = 0, Sick = 0, Dead = 0; float Hp = 0; };
	TMap<FString, FGrp> Groups;
	TArray<FString> Order;
	for (const FFSFishData& F : TD.Fish)
	{
		if (!Groups.Contains(F.Sp)) Order.Add(F.Sp);
		FGrp& Gp = Groups.FindOrAdd(F.Sp);
		if (F.IsFry() && !F.bDead) continue;
		if (F.bDead) Gp.Dead++;
		else { Gp.N++; Gp.Hp += F.Health; if (F.bSick) Gp.Sick++; }
	}
	if (Order.Num() == 0) Line(TEXT("  (no fish - carry a fish box here and press E)"), CDim);
	for (const FString& Sp : Order)
	{
		const FGrp& Gp = Groups[Sp];
		FString S = FString::Printf(TEXT("  %s x%d   health %d%%"), *Cat().ItemName(Sp), Gp.N, FMath::RoundToInt(Gp.Hp / FMath::Max(Gp.N, 1)));
		if (Gp.Sick > 0) S += FString::Printf(TEXT("  %d sick"), Gp.Sick);
		if (Gp.Dead > 0) S += FString::Printf(TEXT("  %d DEAD"), Gp.Dead);
		S += FString::Printf(TEXT("   (%s each)"), *M(G->GetPrice(Sp)));
		Line(S, Gp.Dead > 0 ? CBad : (Gp.Sick > 0 ? CWarn : FLinearColor::White));
		const FString Bt = T->BreedingText(Sp);
		if (!Bt.IsEmpty()) Line(TEXT("      Breeding: ") + Bt, FLinearColor(1, 0.78f, 0.88f));
	}
	RY += 8;
	Txt(FString::Printf(TEXT("Plants & decorations (plants %d/%d, decorations %d/%d)"), TD.Plants.Num(), T->MaxItems(), TD.Decor.Num(), T->MaxDecor()), X, RY, 19, CHead);
	RY += 28;
	FString Items;
	for (const FFSPlantData& P : TD.Plants) Items += FString::Printf(TEXT("%s (%d%%), "), *Cat().ItemName(P.Id), FMath::RoundToInt(P.Growth * 100));
	for (const FFSDecorData& Dd : TD.Decor) Items += Cat().ItemName(Dd.Id) + TEXT(", ");
	Line(Items.IsEmpty() ? FString(TEXT("  (none)")) : Items.LeftChop(2), CDim);

	// actions
	const float BX = X + 880, BW = 360;
	float BY = Y;
	Txt(TEXT("Care actions"), BX, BY, 20, CHead);
	BY += 36;
	auto Act = [&](const FString& L, bool bEnabled = true) { const bool R = Btn(BX, BY, BW, 44, L, bEnabled); BY += 52; return R; };
	if (Act(TEXT("Feed the fish"))) T->Feed();
	if (Act(TEXT("Scrub algae off the glass"))) T->Scrub();
	if (Act(TEXT("Water change"))) T->WaterChange();
	const int32 Med = G->Backstock.FindRef(TEXT("medicine"));
	if (Act(FString::Printf(TEXT("Give medicine (%d in storage)"), Med)))
	{
		if (Med <= 0) G->Notify(TEXT("No Fish Medicine in storage! Order some and put it on the storage rack."), FLinearColor(1, 0.6f, 0.4f));
		else
		{
			if (Med - 1 <= 0) G->Backstock.Remove(TEXT("medicine"));
			else G->Backstock[TEXT("medicine")] = Med - 1;
			T->Treat();
			Store->RefreshStorageVis();
			G->Notify(TEXT("Medicine added. Sick fish will recover over the next hours."), FLinearColor(0.6f, 1, 0.7f));
		}
	}
	if (Act(TEXT("Net out dead fish"), T->DeadCount() > 0))
		G->Notify(FString::Printf(TEXT("Removed %d dead fish."), T->RemoveDead()), FLinearColor(0.8f, 0.8f, 0.8f));
	if (Act(TEXT("Remove last plant/decoration (to storage)"), TD.Plants.Num() + TD.Decor.Num() > 0))
	{
		const FString Nm = T->RemoveLastItem();
		if (!Nm.IsEmpty()) { G->Notify(FString::Printf(TEXT("Moved %s to storage."), *Nm), FLinearColor(0.7f, 0.9f, 1)); Store->RefreshStorageVis(); }
	}
	BY += 10;
	Txt(TEXT("FinFeed"), BX, BY, 20, CHead);
	BY += 32;
	static const TCHAR* Captions[] = {TEXT("Look at this beauty! Come see it in store."), TEXT("Fresh tank, happy fish."), TEXT("New arrivals just went in!"),
		TEXT("Tank goals. #plantedtank"), TEXT("Our fish say hi!")};
	if (TankCaption.IsEmpty()) TankCaption = Captions[FMath::RandRange(0, 4)];
	BY += Para(TEXT("Caption: ") + TankCaption, BX, BY, BW, 15, CDim) + 6;
	if (Btn(BX, BY, BW * 0.68f, 44, TEXT("Post a photo of this tank"))) { Store->PublishOwnPost(T, TankCaption); TankCaption.Empty(); }
	if (Btn(BX + BW * 0.7f, BY, BW * 0.3f, 44, TEXT("New caption"))) TankCaption.Empty();
	BY += 60;
	Para(G->LocalizeKeys(TEXT("Tip: bring boxes of filters, lights, heaters, gravel, plants or decor here and press [E] to add them.")), BX, BY, BW, 15, CDim);
}

// ================================================================== checkout
void AFSHUD::DrawRegister()
{
	AFSRegister* R = RegRef.Get();
	if (!R) { Close(); return; }
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	const float W = Panel(TEXT("Checkout"), 1100, 820, X, Y);
	AFSCustomer* C = R->Cust;
	if (!C || R->Phase == TEXT("idle"))
	{
		Txt(R->Queue.Num() > 0 ? TEXT("The next customer is walking up...") : TEXT("No customers waiting. Close this screen and keep working."), X, Y + 10, 20, CDim);
		return;
	}
	const float Total = C->Total();
	// item list
	Txt(FString::Printf(TEXT("Items (%d)"), R->Units.Num()), X, Y, 20, CHead);
	const float LY = Y + 34, LH = 560, RH = 44;
	const float Off = Scroll(TEXT("units"), X, LY, 520, LH, R->Units.Num() * RH);
	int32 NextUnscanned = -1;
	for (int32 I = 0; I < R->Units.Num(); ++I)
	{
		if (NextUnscanned < 0 && !R->Units[I].bScanned) NextUnscanned = I;
		const float RY = LY + I * RH - Off;
		if (!Visible(RY, RH - 4, LY, LH)) continue;
		const AFSRegister::FUnit& U = R->Units[I];
		Fill(X, RY, 510, RH - 4, U.bScanned ? FLinearColor(0.08f, 0.18f, 0.1f, 0.9f) : FLinearColor(0.08f, 0.11f, 0.16f, 0.9f));
		Txt(U.Name, X + 10, RY + 10, 17);
		if (U.bScanned) TxtR(M(U.Price), X + 500, RY + 10, 17, CGood);
		else if (Btn(X + 400, RY + 4, 100, 32, TEXT("Scan"), R->Phase == TEXT("scan"), false, 15)) R->ScanUnit(I);
	}
	const float PX = X + 560, PW = W - 560;
	float PY = Y;
	float Sub = 0;
	for (const AFSRegister::FUnit& U : R->Units) if (U.bScanned) Sub += U.Price;
	Txt(FString::Printf(TEXT("Total: %s"), *M(R->AllScanned() ? Total : Sub)), PX, PY, 30, FLinearColor::White);
	PY += 50;
	if (R->Phase == TEXT("scan"))
	{
		Para(TEXT("Scan every item (click Scan, or press Space to scan the next one)."), PX, PY, PW, 17, CDim);
		if (NextUnscanned >= 0 && Key(EKeys::SpaceBar)) R->ScanUnit(NextUnscanned);
		if (Btn(PX, PY + 60, 260, 48, TEXT("Scan next item"), NextUnscanned >= 0) && NextUnscanned >= 0) R->ScanUnit(NextUnscanned);
	}
	else if (R->Phase == TEXT("pay_cash"))
	{
		Txt(FString::Printf(TEXT("The customer hands you %s in cash."), *M(R->Given)), PX, PY, 18);
		if (Btn(PX, PY + 40, 260, 48, TEXT("Take the cash")) || Key(EKeys::Enter)) R->TakeCash();
	}
	else if (R->Phase == TEXT("change"))
	{
		Txt(FString::Printf(TEXT("Received: %s"), *M(R->Given)), PX, PY, 18);
		Txt(FString::Printf(TEXT("Change due: %s"), *M(R->ChangeDue())), PX, PY + 28, 22, CWarn);
		const float Counted = R->ChangeCounted();
		Txt(FString::Printf(TEXT("Counted out: %s"), *M(Counted)), PX, PY + 62, 20, FMath::IsNearlyEqual(Counted, R->ChangeDue(), 0.005f) ? CGood : FLinearColor::White);
		PY += 100;
		const TArray<float>& Dn = AFSRegister::Denoms();
		for (int32 I = 0; I < Dn.Num(); ++I)
		{
			const FString L = Dn[I] >= 1.f ? FString::Printf(TEXT("$%d"), (int32)Dn[I]) : FString::Printf(TEXT("%dc"), FMath::RoundToInt(Dn[I] * 100));
			if (Btn(PX + (I % 4) * 120, PY + (I / 4) * 56, 110, 48, L, true, false, 20)) R->AddChange(Dn[I]);
		}
		PY += 2 * 56 + 10;
		Txt(TEXT("In your hand (click to put back):"), PX, PY, 15, CDim);
		PY += 26;
		for (int32 I = 0; I < R->ChangeGiven.Num() && I < 24; ++I)
		{
			const float V = R->ChangeGiven[I];
			const FString L = V >= 1.f ? FString::Printf(TEXT("$%d"), (int32)V) : FString::Printf(TEXT("%dc"), FMath::RoundToInt(V * 100));
			if (Btn(PX + (I % 8) * 60, PY + (I / 8) * 40, 56, 34, L, true, false, 14)) { R->RemoveChange(I); break; }
		}
		PY += 130;
		if (Btn(PX, PY, 300, 52, TEXT("Give change  (Enter)")) || Key(EKeys::Enter)) R->GiveChange();
	}
	else if (R->Phase == TEXT("pay_card"))
	{
		Txt(TEXT("The customer wants to pay by card."), PX, PY, 18);
		if (Btn(PX, PY + 40, 300, 48, TEXT("Swipe the card")) || Key(EKeys::Enter)) R->TakeCard();
	}
	else if (R->Phase == TEXT("card"))
	{
		Txt(TEXT("Type the total on the card terminal:"), PX, PY, 18, CDim);
		const int32 Cents = R->CardEntry.IsEmpty() ? 0 : FCString::Atoi(*R->CardEntry);
		Fill(PX, PY + 34, 360, 60, FLinearColor(0.1f, 0.2f, 0.12f));
		TxtR(FString::Printf(TEXT("$%d.%02d"), Cents / 100, Cents % 100), PX + 345, PY + 44, 32, FLinearColor(0.6f, 1, 0.6f));
		PY += 110;
		static const TCHAR* Keys[] = {TEXT("7"), TEXT("8"), TEXT("9"), TEXT("4"), TEXT("5"), TEXT("6"), TEXT("1"), TEXT("2"), TEXT("3"), TEXT("C"), TEXT("0"), TEXT("OK")};
		for (int32 I = 0; I < 12; ++I)
			if (Btn(PX + (I % 3) * 120, PY + (I / 3) * 62, 110, 54, Keys[I], true, false, 24)) R->KeyPress(Keys[I]);
		static const FKey Digits[] = {EKeys::Zero, EKeys::One, EKeys::Two, EKeys::Three, EKeys::Four, EKeys::Five, EKeys::Six, EKeys::Seven, EKeys::Eight, EKeys::Nine};
		static const FKey Pad[] = {EKeys::NumPadZero, EKeys::NumPadOne, EKeys::NumPadTwo, EKeys::NumPadThree, EKeys::NumPadFour, EKeys::NumPadFive,
			EKeys::NumPadSix, EKeys::NumPadSeven, EKeys::NumPadEight, EKeys::NumPadNine};
		for (int32 D = 0; D < 10; ++D) if (Key(Digits[D]) || Key(Pad[D])) R->KeyPress(FString::FromInt(D));
		if (Key(EKeys::BackSpace) || Key(EKeys::Delete)) R->KeyPress(TEXT("C"));
		if (Key(EKeys::Enter)) R->KeyPress(TEXT("OK"));
	}
	else if (R->Phase == TEXT("done"))
		Txt(TEXT("Approved! Thank you!"), PX, PY, 24, CGood);
	Txt(FString::Printf(TEXT("%d more in line"), FMath::Max(0, R->Queue.Num() - 1)), X, Y + 640, 17, CDim);
	(void)G;
}

// ================================================================== storage
void AFSHUD::DrawStorage()
{
	UFSGame* G = UFSGame::Get(this);
	float X, Y;
	const float W = Panel(TEXT("Storage Rack"), 860, 760, X, Y);
	Txt(TEXT("Take a box of stored items to stock shelves or use on tanks."), X, Y, 16, CDim);
	TArray<FString> Keys;
	for (const auto& B : G->Backstock) if (B.Value > 0 && Cat().Products.Contains(B.Key)) Keys.Add(B.Key);
	Keys.Sort();
	if (Keys.Num() == 0) Txt(TEXT("Storage is empty."), X, Y + 40, 18, CDim);
	const float LY = Y + 36, LH = 600, RH = 48;
	const float Off = Scroll(TEXT("store"), X, LY, W, LH, Keys.Num() * RH);
	for (int32 I = 0; I < Keys.Num(); ++I)
	{
		const float RY = LY + I * RH - Off;
		if (!Visible(RY, RH - 6, LY, LH)) continue;
		const FString& K = Keys[I];
		const int32 Have = G->Backstock.FindRef(K);
		Txt(FString::Printf(TEXT("%s x%d"), *Cat().Products[K].Name, Have), X, RY + 10, 18);
		if (Btn(X + W - 180, RY + 2, 170, 38, TEXT("Take a box"), Store->Player && !Store->Player->Held))
		{
			const int32 Take = FMath::Min(Have, Cat().Products[K].Box);
			if (Take <= 0) break;
			if (Have - Take <= 0) G->Backstock.Remove(K); else G->Backstock[K] = Have - Take;
			Close();
			FFSBoxSave C; C.Type = TEXT("product"); C.Id = K; C.Count = Take;
			AFSBox* B = Store->SpawnBox(C, Store->Player->GetActorLocation() + FVector(0, 0, 100));
			Store->Player->PickUp(B);
			Store->RefreshStorageVis();
			break;
		}
	}
}

// ================================================================== end of day
void AFSHUD::DrawReport()
{
	UFSGame* G = UFSGame::Get(this);
	Fill(0, 0, 1920, 1080, FLinearColor(0.f, 0.f, 0.02f, 0.6f));
	float X, Y;
	Panel(FString::Printf(TEXT("End of Day %d Report"), G->Day), 860, 960, X, Y, false);
	const FFSToday& T = G->Today;
	float RY = Y;
	auto L = [&](const FString& S, const FLinearColor& C = FLinearColor::White, float Px = 17.f) { RY += Txt(S, X, RY, Px, C) + 2; };
	L(TEXT("The store is closed for the night."), FLinearColor::White, 22);
	RY += 8;
	L(TEXT("Sales"), CHead, 19);
	L(FString::Printf(TEXT("  Revenue: %s"), *M(T.Revenue)), CGood);
	L(FString::Printf(TEXT("  Customers served: %d    Items sold: %d    Fish sold: %d"), T.Customers, T.ItemsSold, T.FishSold));
	RY += 8;
	L(TEXT("Expenses today"), CHead, 19);
	L(FString::Printf(TEXT("  Stock & furniture orders: %s"), *M(T.StockSpent)), FLinearColor(1, 0.6f, 0.45f));
	L(FString::Printf(TEXT("  Upgrades & other: %s"), *M(T.OtherSpent)), FLinearColor(1, 0.6f, 0.45f));
	L(FString::Printf(TEXT("  Staff wages: %s"), *M(DayCosts.Wages)), FLinearColor(1, 0.6f, 0.45f));
	L(FString::Printf(TEXT("  Bills paid today: %s"), *M(T.BillsPaid)), FLinearColor(1, 0.6f, 0.45f));
	const float Net = T.Revenue - T.StockSpent - T.OtherSpent - DayCosts.Wages - T.BillsPaid;
	L(FString::Printf(TEXT("  Net today: %s"), *M(Net)), Net >= 0 ? CGood : CBad, 19);
	RY += 8;
	L(FString::Printf(TEXT("Utilities used today (billed every %d days)"), UFSGame::BILL_PERIOD), CHead, 19);
	L(FString::Printf(TEXT("  Electricity %s   Water %s   Rent %s"), *M(DayCosts.Electric), *M(DayCosts.Water), *M(DayCosts.Rent)));
	if (DayCosts.NewBills.Num() > 0)
	{
		L(TEXT("New bills arrived!"), CWarn);
		for (const FFSBill& B : DayCosts.NewBills) L(FString::Printf(TEXT("  %s: %s, due by day %d"), *B.Kind, *M(B.Amount), B.Due));
	}
	int32 Overdue = 0;
	for (int32 I : G->UnpaidBills()) if (G->Day >= G->Bills[I].Due) ++Overdue;
	if (Overdue > 0) L(FString::Printf(TEXT("%d bill(s) due or overdue! Pay them on the computer."), Overdue), CBad);
	RY += 8;
	L(TEXT("Fish care"), CHead, 19);
	L(FString::Printf(TEXT("  Fish deaths today: %d"), T.FishDied), T.FishDied > 0 ? CBad : FLinearColor::White);
	int32 Problems = 0;
	for (AFSTank* Tk : Store->Tanks) if (Tk && Tk->Needs().Num() > 0) ++Problems;
	L(FString::Printf(TEXT("  Tanks needing attention: %d"), Problems));
	const float RepD = G->Reputation - T.RepStart;
	L(FString::Printf(TEXT("Reputation: %d%% (%s%.1f today)"), FMath::RoundToInt(G->Reputation), RepD >= 0 ? TEXT("+") : TEXT(""), RepD));
	if (T.Complaints.Num() > 0)
	{
		L(TEXT("Customer complaints:"));
		for (const auto& Cp : T.Complaints) L(FString::Printf(TEXT("  %s x%d"), *Cp.Key, Cp.Value), CWarn);
	}
	L(FString::Printf(TEXT("Money: %s     Level: %d"), *M(G->Money), G->Level()), FLinearColor::White, 19);
	if (Btn(X, Y + 960 - 66 - 70, 820, 52, FString::Printf(TEXT("Go home and sleep  (start Day %d, auto-save)"), G->Day + 1)))
	{
		Screen = EScreen::None;   // leave the report first, so the world wakes up
		Open(EScreen::None);
		Store->SleepAndStartNextDay();
	}
}

// ================================================================== phone
void AFSHUD::DrawPhone()
{
	UFSGame* G = UFSGame::Get(this);
	const float PW = 560, PH = 980, X0 = 1920 - PW - 60, Y0 = 50;
	Fill(X0 - 12, Y0 - 12, PW + 24, PH + 24, FLinearColor(0.02f, 0.02f, 0.03f, 0.98f));
	Fill(X0, Y0, PW, PH, FLinearColor(0.05f, 0.08f, 0.12f, 0.98f));
	Txt(UFSGame::FmtTime(G->Minutes), X0 + 16, Y0 + 8, 15, CDim);
	TxtR(FString::Printf(TEXT("Day %d   %s"), G->Day, *M(G->Money)), X0 + PW - 16, Y0 + 8, 15, CDim);
	const float X = X0 + 20, Y = Y0 + 44, W = PW - 40, H = PH - 120;
	if (PhoneApp.IsEmpty())
	{
		Txt(TEXT("Phone"), X, Y, 26, CHead);
		struct FApp { const TCHAR* Id; const TCHAR* Name; FLinearColor C; };
		const FApp Apps[] = {{TEXT("finfeed"), TEXT("FinFeed"), FLinearColor(0.1f, 0.5f, 0.7f)}, {TEXT("messages"), TEXT("Messages"), FLinearColor(0.15f, 0.6f, 0.25f)},
			{TEXT("weather"), TEXT("Weather"), FLinearColor(0.15f, 0.4f, 0.85f)}, {TEXT("monitor"), TEXT("Tank Monitor"), FLinearColor(0.05f, 0.5f, 0.48f)},
			{TEXT("bank"), TEXT("Bank"), FLinearColor(0.85f, 0.5f, 0.1f)}, {TEXT("orders"), TEXT("Orders"), FLinearColor(0.75f, 0.2f, 0.3f)}};
		for (int32 I = 0; I < 6; ++I)
		{
			const float AX = X + (I % 3) * 175, AY = Y + 60 + (I / 3) * 180;
			Fill(AX + 20, AY, 120, 120, Apps[I].C);
			if (Hover(AX + 20, AY, 120, 120)) Frame(AX + 20, AY, 120, 120, FLinearColor::White, 2.f);
			TxtC(Apps[I].Name, AX + 80, AY + 128, 16, FLinearColor::White);
			int32 Badge = 0;
			if (FString(Apps[I].Id) == TEXT("messages")) Badge = G->UnreadCount();
			if (FString(Apps[I].Id) == TEXT("bank")) Badge = G->UnpaidBills().Num();
			if (FString(Apps[I].Id) == TEXT("monitor")) for (AFSTank* T : Store->Tanks) if (T && T->Needs().Num() > 0) ++Badge;
			if (Badge > 0) { Fill(AX + 122, AY - 8, 30, 26, CBad); TxtC(FString::FromInt(Badge), AX + 137, AY - 6, 16, FLinearColor::White); }
			if (Hover(AX + 20, AY, 120, 120) && bClick) { bClick = false; PhoneApp = Apps[I].Id; Scrolls.Empty(); }
		}
		Para(G->LocalizeKeys(TEXT("[P] puts the phone away.")), X, Y0 + PH - 50, W, 15, CDim);
		return;
	}
	if (Btn(X, Y0 + PH - 64, W, 46, TEXT("Home"))) { PhoneApp.Empty(); Scrolls.Empty(); return; }
	if (PhoneApp == TEXT("finfeed")) DrawFeed(X, Y, W, H);
	else if (PhoneApp == TEXT("orders"))
	{
		Txt(TEXT("Orders (10% app fee)"), X, Y, 22, CHead);
		DrawShop(X, Y + 40, W, H - 40, UFSGame::MOBILE_FEE);
	}
	else if (PhoneApp == TEXT("messages"))
	{
		Txt(TEXT("Messages"), X, Y, 22, CHead);
		TArray<float> Hs;
		float Total = 0;
		for (const FFSMessage& Ms : G->Messages) { const float CH = 46 + Wrap(Ms.Text, W - 30, 15).Num() * 19.f; Hs.Add(CH); Total += CH + 8; }
		const float LY = Y + 40, LH = H - 40;
		const float Off = Scroll(TEXT("msgs"), X, LY, W, LH, Total);
		float RY = LY - Off;
		for (int32 I = 0; I < G->Messages.Num(); ++I)
		{
			FFSMessage& Ms = G->Messages[I];
			if (Visible(RY, Hs[I], LY, LH))
			{
				Fill(X, RY, W - 10, Hs[I], Ms.bRead ? FLinearColor(0.08f, 0.1f, 0.14f) : FLinearColor(0.1f, 0.18f, 0.12f));
				Txt(Ms.From, X + 10, RY + 6, 16, Ms.Kind == TEXT("alert") ? CWarn : CHead);
				TxtR(FString::Printf(TEXT("Day %d %s"), Ms.Day, *UFSGame::FmtTime(Ms.Min)), X + W - 20, RY + 8, 13, CDim);
				Para(Ms.Text, X + 10, RY + 34, W - 30, 15);
				Ms.bRead = true;
			}
			RY += Hs[I] + 8;
		}
		if (G->Messages.Num() == 0) Txt(TEXT("No messages."), X, LY, 16, CDim);
	}
	else if (PhoneApp == TEXT("weather"))
	{
		const FFSWeather& Wx = G->Wx();
		Txt(TEXT("Weather"), X, Y, 22, CHead);
		Txt(FString::Printf(TEXT("%s  %.0f C"), *Wx.Name, Wx.Temp), X, Y + 50, 34);
		float RY = Y + 100 + Para(Wx.Note, X, Y + 100, W, 16, CDim);
		RY += Txt(FString::Printf(TEXT("Customers today: x%.2f"), Wx.Mult), X, RY + 10, 17) + 30;
		Txt(TEXT("Forecast"), X, RY, 20, CHead);
		RY += 34;
		for (int32 I = 0; I < G->Forecast.Num(); ++I)
		{
			const FFSWeather* F = UFSGame::WeatherTable().Find(G->Forecast[I]);
			Txt(FString::Printf(TEXT("Day %d: %s"), G->Day + I + 1, F ? *F->Name : *G->Forecast[I]), X, RY, 17);
			RY += 28;
		}
	}
	else if (PhoneApp == TEXT("monitor"))
	{
		Txt(TEXT("Tank Monitor"), X, Y, 22, CHead);
		const float LY = Y + 40, LH = H - 40, RH = 86;
		const float Off = Scroll(TEXT("mon"), X, LY, W, LH, Store->Tanks.Num() * RH);
		for (int32 I = 0; I < Store->Tanks.Num(); ++I)
		{
			AFSTank* T = Store->Tanks[I];
			const float RY = LY + I * RH - Off;
			if (!T || !Visible(RY, RH - 6, LY, LH)) continue;
			const TArray<FString> Needs = T->Needs();
			Fill(X, RY, W - 10, RH - 6, FLinearColor(0.08f, 0.1f, 0.14f));
			Txt(FString::Printf(TEXT("Tank %d - %s"), I + 1, T->Spec ? *T->Spec->Name : TEXT("")), X + 10, RY + 6, 16);
			Txt(FString::Printf(TEXT("Quality %d%%   Fish %d   Hunger %d%%"), FMath::RoundToInt(T->Quality()), T->LivingCount(), FMath::RoundToInt(T->AvgHunger())), X + 10, RY + 30, 14, CDim);
			Txt(Needs.Num() ? FString::Join(Needs, TEXT(", ")) : FString(TEXT("All good")), X + 10, RY + 52, 15, Needs.Num() ? CBad : CGood);
		}
	}
	else if (PhoneApp == TEXT("bank"))
	{
		Txt(TEXT("Bank"), X, Y, 22, CHead);
		Txt(M(G->Money), X, Y + 44, 36, G->Money >= 0 ? CGood : CBad);
		Txt(FString::Printf(TEXT("Revenue today: %s"), *M(G->Today.Revenue)), X, Y + 100, 17);
		float RY = Y + 150;
		Txt(TEXT("Unpaid bills"), X, RY, 20, CHead);
		RY += 34;
		const TArray<int32> Un = G->UnpaidBills();
		if (Un.Num() == 0) Txt(TEXT("None."), X, RY, 16, CGood);
		for (int32 I : Un)
		{
			const FFSBill& B = G->Bills[I];
			Txt(FString::Printf(TEXT("%s %s (due day %d)"), *B.Kind, *M(B.Amount), B.Due), X, RY + 8, 16, G->Day > B.Due ? CBad : FLinearColor::White);
			if (Btn(X + W - 100, RY, 90, 36, TEXT("Pay"), G->CanAfford(B.Amount))) { G->PayBill(I); break; }
			RY += 44;
		}
	}
}
