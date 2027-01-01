#include "RallyAccount.h"

#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "HttpModule.h"
#include "Interfaces/IHttpRequest.h"
#include "Interfaces/IHttpResponse.h"
#include "Misc/ConfigCacheIni.h"
#include "RallyProfile.h"
#include "RallyUnreal.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Serialization/JsonWriter.h"

namespace
{
const char* const SessionKey = "rally.sessao";
const TCHAR* const NoNetwork = TEXT("Sem conexão com o servidor. Confira a internet e tente de novo.");

FString Field(const FJsonObject& From, const TCHAR* Name)
{
	FString Value;
	From.TryGetStringField(Name, Value);
	return Value;
}
bool Flag(const FJsonObject& From, const TCHAR* Name)
{
	bool bValue = false;
	From.TryGetBoolField(Name, bValue);
	return bValue;
}
int32 Number(const FJsonObject& From, const TCHAR* Name)
{
	double Value = 0.0;
	From.TryGetNumberField(Name, Value);
	return static_cast<int32>(Value);
}
}

URallyAccount* URallyAccount::Get(const UObject* WorldContext)
{
	const UWorld* World = GEngine ? GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull) : nullptr;
	UGameInstance* Game = World ? World->GetGameInstance() : nullptr;
	return Game ? Game->GetSubsystem<URallyAccount>() : nullptr;
}

void URallyAccount::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	Profile = Cast<URallyProfile>(Collection.InitializeDependency(URallyProfile::StaticClass()));
	GConfig->GetString(TEXT("RallyAccount"), TEXT("Url"), Url, GGameIni);
	GConfig->GetString(TEXT("RallyAccount"), TEXT("PublishableKey"), Key, GGameIni);
	Url.TrimStartAndEndInline();
	Key.TrimStartAndEndInline();
	Url.RemoveFromEnd(TEXT("/"));
	if (!Profile || Key.IsEmpty() || !Url.StartsWith(TEXT("https://")))
	{
		if (!Url.IsEmpty()) UE_LOG(LogRally, Warning, TEXT("[RallyAccount] incompleto: precisa de Url https:// e PublishableKey. Conta desligada."));
		return;
	}
	Current = ERallyAccount::SignedOut;
	Token = RallyText::ToUE(Profile->Data.Store.Text(SessionKey));
	Tag = RallyText::ToUE(Profile->Data.Account());
	Ticker = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &URallyAccount::Poll), 1.f);
	if (!Token.IsEmpty()) Restore();
}

void URallyAccount::Deinitialize()
{
	FTSTicker::GetCoreTicker().RemoveTicker(Ticker);
	++Session;
	Super::Deinitialize();
}

void URallyAccount::Call(const TCHAR* Name, const TSharedRef<FJsonObject>& Args, FReplyHandler Done)
{
	const FString Function(Name);
	if (Function != TEXT("entrar") && Function != TEXT("criar_conta")) Args->SetStringField(TEXT("p_token"), Token);
	FString Body;
	const TSharedRef<TJsonWriter<>> Writer = TJsonWriterFactory<>::Create(&Body);
	FJsonSerializer::Serialize(Args, Writer);

	const TSharedRef<IHttpRequest, ESPMode::ThreadSafe> Request = FHttpModule::Get().CreateRequest();
	Request->SetURL(Url + TEXT("/rest/v1/rpc/rally_") + Function);
	Request->SetVerb(TEXT("POST"));
	Request->SetHeader(TEXT("Content-Type"), TEXT("application/json"));
	Request->SetHeader(TEXT("apikey"), Key);
	Request->SetContentAsString(Body);
	Request->SetTimeout(12.f);
	Request->OnProcessRequestComplete().BindWeakLambda(this, [this, Function, Asked = Session, Done = MoveTemp(Done)](FHttpRequestPtr, FHttpResponsePtr Response, bool bOk)
	{
		if (Asked != Session) return;
		TSharedPtr<FJsonObject> Reply;
		const int32 Code = bOk && Response.IsValid() ? Response->GetResponseCode() : 0;
		if (Code >= 200 && Code < 300)
		{
			const TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Response->GetContentAsString());
			FJsonSerializer::Deserialize(Reader, Reply);
			if (!Reply.IsValid())
			{
				Done(FJsonObject(), TEXT("O servidor não respondeu direito."), false);
				return;
			}
			Done(*Reply, Field(*Reply, TEXT("erro")), false);
			return;
		}
		UE_LOG(LogRally, Warning, TEXT("Conta: %s falhou (HTTP %d)"), *Function, Code);
		Done(FJsonObject(), NoNetwork, true);
	});
	if (!Request->ProcessRequest()) UE_LOG(LogRally, Warning, TEXT("Conta: pedido %s nao saiu"), *Function);
}

void URallyAccount::Ask(const TCHAR* Name, const TSharedRef<FJsonObject>& Args, TFunction<void(const FJsonObject&)> Done)
{
	if (bBusy || Current == ERallyAccount::Disabled) return;
	bBusy = true;
	Say(FString());
	Call(Name, Args, [this, Done = MoveTemp(Done)](const FJsonObject& Reply, const FString& Error, bool)
	{
		bBusy = false;
		if (Error == TEXT("sessao")) { Expire(); return; }
		if (!Error.IsEmpty()) { Say(Error); return; }
		Done(Reply);
		OnChanged.Broadcast();
	});
}

FString URallyAccount::CheckTag(const FString& Gamertag)
{
	bool bGood = Gamertag.Len() >= 3 && Gamertag.Len() <= 16;
	for (const TCHAR C : Gamertag) bGood &= (C >= 'a' && C <= 'z') || (C >= 'A' && C <= 'Z') || (C >= '0' && C <= '9') || C == '_';
	return bGood ? FString() : FString(TEXT("A gamertag tem de 3 a 16 letras sem acento, números ou _."));
}

FString URallyAccount::CheckPassword(const FString& Password)
{
	return Password.Len() >= 8 ? FString() : FString(TEXT("A senha precisa de pelo menos 8 caracteres."));
}

void URallyAccount::SignIn(const FString& Gamertag, const FString& Password)
{
	const TSharedRef<FJsonObject> Args = MakeShared<FJsonObject>();
	Args->SetStringField(TEXT("p_gamertag"), Gamertag.TrimStartAndEnd());
	Args->SetStringField(TEXT("p_senha"), Password);
	Ask(TEXT("entrar"), Args, [this](const FJsonObject& Reply) { Adopt(Reply); });
}

void URallyAccount::SignUp(const FString& Gamertag, const FString& Password)
{
	const FString Name = Gamertag.TrimStartAndEnd(), Bad = CheckTag(Name), Weak = CheckPassword(Password);
	if (!Bad.IsEmpty() || !Weak.IsEmpty()) { Say(Bad.IsEmpty() ? Weak : Bad); return; }
	const TSharedRef<FJsonObject> Args = MakeShared<FJsonObject>();
	Args->SetStringField(TEXT("p_gamertag"), Name);
	Args->SetStringField(TEXT("p_senha"), Password);
	Ask(TEXT("criar_conta"), Args, [this](const FJsonObject& Reply) { Adopt(Reply); });
}

void URallyAccount::ChangePassword(const FString& Old, const FString& Fresh)
{
	const FString Weak = CheckPassword(Fresh);
	if (!Weak.IsEmpty()) { Say(Weak); return; }
	const TSharedRef<FJsonObject> Args = MakeShared<FJsonObject>();
	Args->SetStringField(TEXT("p_atual"), Old);
	Args->SetStringField(TEXT("p_nova"), Fresh);
	Ask(TEXT("trocar_senha"), Args, [this](const FJsonObject& Reply)
	{
		const FString Renewed = Field(Reply, TEXT("token"));
		if (!Renewed.IsEmpty()) Remember(Renewed);
		const bool bWaiting = Current == ERallyAccount::MustChangePassword;
		if (bWaiting)
		{
			// A senha era provisoria: so agora o progresso da conta pode ser lido.
			Current = ERallyAccount::SignedOut;
			Restore();
		}
		Say(TEXT("Senha trocada."));
	});
}

void URallyAccount::SignOut()
{
	if (bBusy || Current == ERallyAccount::Disabled) return;
	// Ultima gravacao antes de encerrar. Sem internet, o que faltou fica guardado no aparelho para a proxima entrada.
	bBusy = true;
	OnChanged.Broadcast();
	Profile->Data.Flush();
	Push([this]
	{
		Call(TEXT("sair"), MakeShared<FJsonObject>(), [](const FJsonObject&, const FString&, bool) {});
		bBusy = false;
		Forget();
		Say(TEXT("Você saiu da conta."));
	});
}

void URallyAccount::Erase(const FString& Password)
{
	const TSharedRef<FJsonObject> Args = MakeShared<FJsonObject>();
	Args->SetStringField(TEXT("p_senha"), Password);
	Ask(TEXT("excluir_conta"), Args, [this](const FJsonObject&)
	{
		const std::string Kept = "rally.guardado." + RallyText::FromUE(Tag);
		Forget();
		// A conta deixou de existir: nao ha para onde enviar o que tinha sobrado.
		Profile->Data.Store.Erase(Kept);
		Profile->Data.Save();
		Say(TEXT("Conta excluída."));
	});
}

void URallyAccount::Adopt(const FJsonObject& Reply)
{
	++Session;
	bSending = false;
	Remember(Field(Reply, TEXT("token")));
	Tag = Field(Reply, TEXT("gamertag"));
	if (Flag(Reply, TEXT("trocar_senha")))
	{
		Current = ERallyAccount::MustChangePassword;
		OnChanged.Broadcast();
		return;
	}
	Enter(Reply);
}

void URallyAccount::Enter(const FJsonObject& Reply)
{
	Tag = Field(Reply, TEXT("gamertag"));
	bAdmin = Flag(Reply, TEXT("admin"));
	Profile->Data.Infinite = bAdmin;
	Current = ERallyAccount::SignedIn;
	Saving = ERallySync::Saved;
	if (Profile->Data.EnterAccount(RallyText::FromUE(Tag), Number(Reply, TEXT("revisao")), RallyText::FromUE(Field(Reply, TEXT("dados"))))) Push();
	OnChanged.Broadcast();
}

void URallyAccount::Restore()
{
	if (bRestoring || Token.IsEmpty()) return;
	bRestoring = true;
	Call(TEXT("minha_conta"), MakeShared<FJsonObject>(), [this](const FJsonObject& Reply, const FString& Error, bool bOffline)
	{
		bRestoring = false;
		if (Current == ERallyAccount::SignedIn) return;
		if (Error == TEXT("sessao")) { Expire(); return; }
		if (!Error.IsEmpty())
		{
			if (bOffline) Saving = ERallySync::Offline; else Say(Error);
			NextTry = FPlatformTime::Seconds() + 15.0;
			OnChanged.Broadcast();
			return;
		}
		if (Flag(Reply, TEXT("trocar_senha")))
		{
			Tag = Field(Reply, TEXT("gamertag"));
			Current = ERallyAccount::MustChangePassword;
			OnChanged.Broadcast();
			return;
		}
		Enter(Reply);
	});
}

void URallyAccount::Push(TFunction<void()> Then)
{
	if (Current != ERallyAccount::SignedIn || Token.IsEmpty() || (bSending && !Then)) { if (Then) Then(); return; }
	if (!Then && !Profile->Data.Pending()) return;
	bSending = true;
	Saving = ERallySync::Saving;
	const TSharedRef<FJsonObject> Args = MakeShared<FJsonObject>();
	Args->SetStringField(TEXT("p_dados"), RallyText::ToUE(Profile->Data.Send()));
	// A revisao impede gravar por cima do que outro aparelho salvou.
	Args->SetNumberField(TEXT("p_revisao"), Profile->Data.Revision());
	const int32 Version = Profile->Version();
	OnChanged.Broadcast();
	Call(TEXT("salvar"), Args, [this, Version, Then = MoveTemp(Then)](const FJsonObject& Reply, const FString& Error, bool bOffline)
	{
		bSending = false;
		NextTry = FPlatformTime::Seconds() + (bOffline ? 10.0 : 3.0);
		if (Error == TEXT("sessao")) { bBusy = false; Expire(); return; }
		if (bOffline) Saving = ERallySync::Offline;
		else if (!Error.IsEmpty())
		{
			// Recusado pelo banco: espera a proxima mudanca antes de insistir.
			Saving = ERallySync::Refused;
			NextTry = FPlatformTime::Seconds() + 60.0;
			Say(TEXT("O progresso não foi salvo na conta: ") + Error);
		}
		else if (Flag(Reply, TEXT("conflito")))
		{
			// Outro aparelho gravou antes: o perfil junta os dois e Enter grava de novo.
			if (!Then) { Enter(Reply); return; }
			Profile->Data.EnterAccount(RallyText::FromUE(Tag), Number(Reply, TEXT("revisao")), RallyText::FromUE(Field(Reply, TEXT("dados"))));
		}
		else
		{
			Profile->Data.MarkSaved(Number(Reply, TEXT("revisao")), Profile->Version() == Version);
			Saving = ERallySync::Saved;
		}
		if (Then) Then();
		OnChanged.Broadcast();
	});
}

bool URallyAccount::Poll(float)
{
	if (bBusy || bSending || FPlatformTime::Seconds() < NextTry) return true;
	if (Current == ERallyAccount::SignedIn) Push();
	else if (Current == ERallyAccount::SignedOut && !Token.IsEmpty()) Restore();
	return true;
}

void URallyAccount::Expire()
{
	const bool bHad = Current == ERallyAccount::SignedIn;
	Forget();
	if (bHad) Say(TEXT("Sua sessão terminou. Entre de novo."));
}

void URallyAccount::Forget()
{
	++Session;
	bBusy = bSending = bRestoring = bAdmin = false;
	Remember(FString());
	Tag.Reset();
	Profile->Data.Infinite = false;
	if (Profile->Data.HasAccount()) Profile->Data.LeaveAccount();
	Current = ERallyAccount::SignedOut;
	Saving = ERallySync::Saved;
	OnChanged.Broadcast();
}

void URallyAccount::Remember(const FString& Value)
{
	Token = Value;
	if (Value.IsEmpty()) Profile->Data.Store.Erase(SessionKey); else Profile->Data.Store.SetText(SessionKey, RallyText::FromUE(Value));
	Profile->Data.Save();
}

void URallyAccount::Say(const FString& Text)
{
	Message = Text;
	OnChanged.Broadcast();
}
