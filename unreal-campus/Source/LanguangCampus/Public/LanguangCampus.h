#pragma once

#include "Modules/ModuleManager.h"

class FLanguangCampusModule final : public FDefaultGameModuleImpl
{
public:
    virtual void StartupModule() override;
    virtual void ShutdownModule() override;
};

IMPLEMENT_PRIMARY_GAME_MODULE(FLanguangCampusModule, LanguangCampus, "LanguangCampus");
