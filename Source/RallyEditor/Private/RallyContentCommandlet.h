#pragma once

#include "CoreMinimal.h"
#include "Commandlets/Commandlet.h"
#include "RallyContentCommandlet.generated.h"

class UMaterialInterface;
class UStaticMesh;

/**
 * UnrealEditor-Cmd RallyUnreal.uproject -run=RallyContent
 * Transforma SourceArt/ (feito por Tools/Exporter) em assets de /Game/Gerado. Ordem: texturas, sons, materiais, malhas.
 * Opcoes: -Partes=texturas+sons+materiais+malhas faz so algumas. Devolve 1 se qualquer arquivo falhar.
 */
UCLASS()
class URallyContentCommandlet : public UCommandlet
{
	GENERATED_BODY()
public:
	URallyContentCommandlet();
	virtual int32 Main(const FString& Params) override;

private:
	void ImportTextures();
	void ImportSounds();
	void ImportMeshes();

	/** Malha com os seus niveis de detalhe: Files[0] e a de perto. Nulo (e um erro contado) se algum arquivo nao presta. */
	UStaticMesh* MakeMesh(const FString& Folder, const FString& Name, const TArray<FString>& Files);
	UMaterialInterface* FindMaterial(const FString& Name);
	UPackage* NewPackage(const FString& Folder, const FString& Name) const;
	void Save(UObject* Asset);
	void Fail(const FString& Why);

	/** O commandlet fica na raiz do coletor de lixo: o que esta aqui sobrevive entre os lotes. */
	UPROPERTY() TMap<FString, TObjectPtr<UMaterialInterface>> Materials;

	FString Source;
	int32 Failures = 0, Saved = 0;
};
