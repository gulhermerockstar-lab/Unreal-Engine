#pragma once

#include "CoreMinimal.h"
#include "Containers/Ticker.h"
#include "Dom/JsonObject.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "RallyAccount.generated.h"

class URallyProfile;

UENUM()
enum class ERallyAccount : uint8 { Disabled, SignedOut, MustChangePassword, SignedIn };
UENUM()
enum class ERallySync : uint8 { Saved, Saving, Offline, Refused };

DECLARE_MULTICAST_DELEGATE(FRallyAccountChanged);

/**
 * Conta do jogador no mesmo banco do jogo original (funcoes rally_* de Servidor/banco.sql).
 * O endereco fica em Config/DefaultGame.ini, secao [RallyAccount], vazio por padrao: sem ele o jogo e so local.
 * A senha so passa pela memoria. No aparelho fica o codigo da sessao, na pasta privada do aplicativo.
 */
UCLASS()
class RALLYUNREAL_API URallyAccount : public UGameInstanceSubsystem
{
	GENERATED_BODY()
public:
	static URallyAccount* Get(const UObject* WorldContext);
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	void SignIn(const FString& Gamertag, const FString& Password);
	void SignUp(const FString& Gamertag, const FString& Password);
	void ChangePassword(const FString& Old, const FString& Fresh);
	void SignOut();
	void Erase(const FString& Password);

	ERallyAccount State() const { return Current; }
	ERallySync Sync() const { return Saving; }
	bool IsBusy() const { return bBusy; }
	bool IsAdmin() const { return bAdmin; }
	const FString& Gamertag() const { return Tag; }
	/** Ultimo aviso para a pessoa; vazio se nao ha. */
	const FString& Notice() const { return Message; }

	FRallyAccountChanged OnChanged;

private:
	using FReplyHandler = TFunction<void(const FJsonObject& Reply, const FString& Error, bool bOffline)>;
	void Call(const TCHAR* Name, const TSharedRef<FJsonObject>& Args, FReplyHandler Done);
	/** Pedido feito pela pessoa: mostra o erro na tela. */
	void Ask(const TCHAR* Name, const TSharedRef<FJsonObject>& Args, TFunction<void(const FJsonObject&)> Done);
	void Enter(const FJsonObject& Reply);
	void Adopt(const FJsonObject& Reply);
	void Restore();
	void Push(TFunction<void()> Then = nullptr);
	void Expire();
	void Forget();
	void Say(const FString& Text);
	void Remember(const FString& Session);
	bool Poll(float Dt);
	static FString CheckTag(const FString& Gamertag);
	static FString CheckPassword(const FString& Password);

	UPROPERTY() TObjectPtr<URallyProfile> Profile;
	FTSTicker::FDelegateHandle Ticker;
	FString Url, Key, Token, Tag, Message;
	ERallyAccount Current = ERallyAccount::Disabled;
	ERallySync Saving = ERallySync::Saved;
	double NextTry = 0.0;
	/** Muda ao sair ou trocar de conta: respostas atrasadas de outra sessao sao ignoradas. */
	int32 Session = 0;
	bool bBusy = false, bAdmin = false, bSending = false, bRestoring = false;
};
