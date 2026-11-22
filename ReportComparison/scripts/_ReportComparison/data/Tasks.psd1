@{
    collect = @(
        @{
            Config   = 'Debug'
            Family   = 'coverlet'
            Platform = 'all'
            Version  = 'all'
            Options  = @('default', 'singlehit')
            Format   = 'cobertura'
        }
        @{
            Config  = 'Release'
            Moniker = 'coverlet-dotnet'
            Version = 'latest'
            Options = 'default'
            Format  = 'cobertura'
        }
        @{
            Config   = 'Debug'
            Family   = 'mscc'
            Platform = 'all'
            Version  = 'all'
            Options  = @('default', 'static')
            Format   = @{
                # TODO this is shorthand for merge tasks with same package
                'cobertura' = 'mscc-xml'
                'mscc-xml'  = 'cobertura'
                'mscc-bin'  = @('mscc-xml', 'cobertura')
            }
        }
        @{
            Config   = 'Debug'
            Family   = 'mscc'
            Platform = 'all'
            Version  = 'all'
            # TODO this is special case to create instrumented assembly without running tests
            Options  = 'instrument'
            Format   = 'none'
        }
        @{
            Config  = 'Release'
            Moniker = 'mscc-dotnet'
            Version = 'latest'
            Options = 'static'
            Format  = @('cobertura', 'mscc-xml')
        }
    )
    merge   = @(
        @{
            Moniker = 'vstest-netsdk'
            Version = 'latest'
            Inputs  = @(
                @{
                    Config  = 'Debug'
                    Moniker = 'mscc-vstest'
                    Version = 'latest'
                    Format  = @{
                        # TODO this denotes either target format or options (or both?)
                        'cobertura' = 'cobertura'
                        'mscc-xml'  = 'mscc-xml'
                        'mscc-bin'  = 'mscc-xml'
                    }
                }
            )
        }
        @{
            Moniker = 'rpg'
            Version = 'all'
            Inputs  = @(
                @{
                    Config  = 'Debug'
                    Moniker = 'mscc-vstest'
                    Version = 'latest'
                    Format  = @{
                        'cobertura' = @('default', 'raw')
                        'mscc-xml'  = 'default'
                    }
                }
                @{
                    Config  = 'Debug'
                    Moniker = 'coverlet-vstest'
                    Version = 'latest'
                    Format  = @{
                        'cobertura' = 'default'
                    }
                }
                @{
                    Config  = 'Debug'
                    Moniker = 'coverlet-vstest'
                    Version = 'latest'
                    Options = 'singlehit'
                    Format  = @{
                        'cobertura' = 'raw'
                    }
                }
            )
        }
    )
    # TODO Decide how to handle test tasks
    test    = @(
        @{
            Config   = 'Debug'
            Family   = 'coverlet'
            Platform = 'vstest'
            Version  = 'latest'
            Options  = @('default', 'singlehit')
            Format   = 'cobertura'
        }
        @{
            Config   = 'Release'
            Family   = 'coverlet'
            Platform = 'vstest'
            Version  = 'latest'
            Options  = 'default'
            Format   = 'cobertura'
        }
        @{
            Config   = 'Debug'
            Family   = 'mscc'
            Platform = 'vstest'
            Version  = 'latest'
            Options  = 'default'
            Format   = @('cobertura', 'mscc-xml')
        }
        @{
            Config   = 'Release'
            Family   = 'mscc'
            Platform = 'vstest'
            Version  = 'latest'
            Options  = 'default'
            Format   = 'mscc-xml'
        }
    )
}
