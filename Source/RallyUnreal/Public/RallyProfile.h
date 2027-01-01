#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Rally/ProfileData.h"
#include <string>
#include "RallyProfile.generated.h"

/** Texto entre o nucleo (UTF-8) e a Unreal. */
namespace RallyText
{
	inline FString ToUE(const std::string& S) { return FString(UTF8_TO_TCHAR(S.c_str())); }
	inline std::string FromUE(const FString& S) { return std::string(TCHAR_TO_UTF8(*S)); }
}

DECLARE_MULTICAST_DELEGATE(FRallyProfileChanged);

/** Progresso do jogador: moedas, carros, mapas, pecas, pinturas, recordes, opcoes. Salva no aparelho e, com conta, no Supabase. Dono: interface. */
UCLASS()
class RALLYUNREAL_API URallyProfile : public UGameInstanceSubsystem
{
	GENERATED_BODY()
public:
	static URallyProfile* Get(const UObject* WorldContext);
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	/** Regras (comprar, montar peca, premio...) ficam em rally::ProfileData, testadas fora da Unreal. Depois de mudar, chame Commit. */
	rally::ProfileData Data;
	void Commit();

	/** Ficha do carro ja com as pecas montadas. */
	rally::CarSpec SpecOf(int32 Car) const;

	/** Carro que a garagem esta mostrando; pode ainda nao ser do jogador. Fora dela, INDEX_NONE. */
	int32 PreviewCar = INDEX_NONE;
	/** O que o menu deve mostrar: o da garagem ou o escolhido. */
	int32 ShownCar() const { return PreviewCar != INDEX_NONE ? PreviewCar : Data.Car(); }

	/** Sobe a cada gravacao; a conta usa para saber se algo mudou durante o envio. */
	int32 Version() const { return Changes; }

	FRallyProfileChanged OnChanged;

private:
	void Load();
	bool Write() const;
	void HandleBackground();

	FDelegateHandle BackgroundHandle;
	int32 Changes = 0;
	/** O arquivo principal esta inteiro, entao pode virar a copia de seguranca. */
	mutable bool bMainGood = false;
};
