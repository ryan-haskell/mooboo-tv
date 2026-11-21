module Api.Response exposing
    ( Response(..), fromResult
    , andThenMaybe
    )

{-|

@docs Response, fromResult

@docs andThenMaybe

-}

import Http


type Response value
    = Loading
    | Success value
    | Failure Http.Error


fromResult : Result Http.Error value -> Response value
fromResult res =
    case res of
        Err reason ->
            Failure reason

        Ok value ->
            Success value


andThenMaybe : (value -> Maybe otherValue) -> Response value -> Maybe otherValue
andThenMaybe fn res =
    case res of
        Success v ->
            fn v

        _ ->
            Nothing
